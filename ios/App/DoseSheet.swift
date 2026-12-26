import SwiftUI

struct DoseSheet: View {
    var due: String
    @State private var key: String?
    @State private var off: Set<String> = []
    @State private var late = false
    @State private var list: CGFloat = 330
    @State private var foot: CGFloat = 150
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.roomy) private var roomy
    @Environment(\.verticalSizeClass) private var tall
    @Environment(\.palette) private var p

    private var slot: Slot? { store.slot(key ?? due, at: router.now) }

    var body: some View {
        Group {
            if let slot { content(slot) } else { lost }
        }
        .frame(maxWidth: roomy ? nil : .infinity, maxHeight: roomy ? nil : .infinity)
        .overlay(alignment: .topTrailing) {
            if tall == .compact {
                Button("Close", image: .icClose) { dismiss() }.labelStyle(.iconOnly).font(.system(size: 17, weight: .semibold))
                    .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle).padding(.top, 20).padding(.trailing, 20)
            }
        }
        .modifier(Frosted())
        .modifier(Themed())
        .onAppear { key = slot?.key }
    }

    private func content(_ slot: Slot) -> some View {
        let nk = nowKey(router.now)
        let pending = store.open(slot, at: router.now)
        let chosen = pending.filter { !off.contains($0.medId) }
        let doses = VStack(spacing: 16) {
            head(slot)
            VStack(spacing: 8) { ForEach(slot.doses, id: \.self) { row($0, slot, nk) } }
        }
        return Group {
            if roomy, slot.doses.count < 7 {
                VStack(spacing: 20) {
                    doses
                    actions(slot, pending, chosen)
                }
                .padding(24).frame(width: 460).fixedSize().presentationSizing(.fitted)
            } else {
                ScrollView { doses.padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 12).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { list = $0 } }
                    .scrollBounceBehavior(.basedOnSize)
                    .safeAreaBar(edge: .bottom) { actions(slot, pending, chosen).padding(.horizontal, 20).padding(.bottom, 8).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { foot = $0 } }
                    .presentationDetents([.height(list + foot)])
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $late) {
            TimePicker(title: "When did you take \(chosen.count == 1 ? "it" : "them")?", day: slot.day, due: slot.key, time: dueTime(slot.key)) { t in
                finish(take(store.state.book, chosen, slot.label, at: "\(slot.day)T\(t)"))
            }
        }
    }

    private func finish(_ o: Outcome?) {
        router.act(o)
        dismiss()
    }

    private func head(_ slot: Slot) -> some View {
        let n = slot.doses.count
        let overdue = !slot.state.settled && minutesLate(slot.key, router.now) > 30
        let day = relDay(slot.day)
        return HStack(spacing: 12) {
            Pip(slot.state == .done ? .taken : overdue ? .nudge : slot.state == .due ? .due : .idle, size: 76, poke: true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(slot.label) · \(slot.state == .upcoming ? "at" : "due") \(fmtTime(slot.key))\(day == "today" ? fmtGap(slot.key, router.now).map { " · \($0)" } ?? "" : ", \(day)")")
                    .font(.display(15, .semibold)).foregroundStyle(p.pipInk).oneLine()
                Text(slot.state == .done ? "All logged" : n == 1 ? "Time for \(store.meds.find(slot.doses[0].medId)?.name ?? "your medicine")" : "Time for \(n) medicines")
                    .font(.display(26, relativeTo: .title2)).oneLine(0.6).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private func row(_ d: Dose, _ slot: Slot, _ nk: String) -> some View {
        if let med = store.meds.find(d.medId) {
            let st = doseState(store.logs, d, nk)
            let log = latestLog(store.logs, d.medId, d.due)
            let on = !off.contains(d.medId)
            HStack(spacing: 8) {
                MedRow(med, amount: log?.amount ?? d.amount, note: st == .taken ? log?.at.map { "taken \(fmtTime($0))" } : st == .skipped ? "skipped" : nil, food: !st.logged, tile: p.milk)
                if st.logged {
                    Button("Clear") { router.act(unlog(store.state.book, d)) }.font(.display(15, .bold)).foregroundStyle(p.pipInk).buttonStyle(.plain).frame(minWidth: 52, minHeight: 44)
                        .accessibilityLabel("Clear \(med.name)")
                } else {
                    Button {
                        Feels.tick()
                        if on { off.insert(d.medId) } else { off.remove(d.medId) }
                    } label: {
                        Tick(on: on, size: 28).frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Include \(med.name)").accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(10).background(p.card, in: .rect(cornerRadius: 22))
        }
    }

    @ViewBuilder private func actions(_ slot: Slot, _ pending: [Dose], _ chosen: [Dose]) -> some View {
        if pending.isEmpty {
            Quiet("Done") { dismiss() }
        } else {
            let n = pending.count
            let behind = slot.state == .upcoming ? 0 : minutesLate(slot.key, router.now)
            let gone = slot.state == .unlogged || (slot.state != .upcoming && slot.day != dayKey(router.now))
            let word = slot.state == .upcoming ? "Take early" : gone ? "Taken at \(fmtTime(slot.key))" : behind >= 15 ? "Taken now" : "Taken"
            GlassEffectContainer {
                VStack(spacing: 10) {
                    Primary(chosen.count < n ? "\(word), \(chosen.count) of \(n)" : n == 1 ? word : n == 2 ? "\(word), both" : "\(word), all \(n)", icon: .icCheck) {
                        finish(gone ? takeOnTime(store.state.book, chosen, slot.label) : take(store.state.book, chosen, slot.label))
                    }
                    .disabled(chosen.isEmpty)
                    if behind >= 15, !gone { Quiet("Taken at \(fmtTime(slot.key))") { finish(takeOnTime(store.state.book, chosen, slot.label)) }.disabled(chosen.isEmpty) }
                    HStack(spacing: 10) {
                        if !gone { Tile("Snooze", .icSnooze) { finish(snooze(store.state.book, slot.group, minutes: 10)) }.accessibilityLabel("Snooze for 10 minutes") }
                        Tile("Log time", .icLogtime) { late = true }.accessibilityLabel("Log at another time").disabled(chosen.isEmpty)
                        Tile("Skip", .icSkip) { finish(skip(store.state.book, chosen, slot.label)) }.disabled(chosen.isEmpty)
                    }
                    if behind >= 60 {
                        Text("Late dose? Check the leaflet or ask your pharmacist.").font(.ui(13)).foregroundStyle(p.soft).multilineTextAlignment(.center).padding(.top, 2)
                    }
                }
            }
        }
    }

    private var lost: some View {
        VStack(spacing: 10) {
            Pip(.lost, size: 112)
            Text("This dose moved").font(.display(24)).oneLine()
            Text("It isn’t on your schedule any more. Today has the latest.").foregroundStyle(p.soft).multilineTextAlignment(.center)
            Primary("Back to today", wide: false) { dismiss() }.padding(.top, 8)
        }
        .padding(24).presentationDetents([.medium])
    }
}
