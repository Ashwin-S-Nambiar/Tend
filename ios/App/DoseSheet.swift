import SwiftUI

struct DoseSheet: View {
    var due: String
    @State private var key: String?
    @State private var off: Set<String> = []
    @State private var late = false
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p

    private var slot: Slot? { store.slot(key ?? due, at: router.now) }

    var body: some View {
        Group {
            if let slot { content(slot) } else { lost }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(Frosted())
        .modifier(Themed())
        .onAppear { key = slot?.key }
    }

    private func content(_ slot: Slot) -> some View {
        let nk = nowKey(router.now)
        let pending = store.open(slot, at: router.now)
        let chosen = pending.filter { !off.contains($0.medId) }
        return ScrollView {
            VStack(spacing: 16) {
                head(slot)
                VStack(spacing: 8) { ForEach(slot.doses, id: \.self) { row($0, slot, nk) } }
            }
            .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaBar(edge: .bottom) { actions(slot, pending, chosen).padding(.horizontal, 20).padding(.bottom, 8) }
        .presentationDetents(slot.doses.count > 3 ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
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
        let overdue = slot.state == .due && router.now.timeIntervalSince(dueDate(slot.key)) > 1800
        let day = relDay(slot.day)
        return HStack(spacing: 12) {
            Pip(slot.state == .done ? .taken : overdue ? .nudge : slot.state == .due ? .due : .idle, size: 76, poke: true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(slot.label) · \(slot.state == .upcoming ? "at" : "due") \(fmtTime(slot.key))\(day == "today" ? "" : ", \(day)")")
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
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 27)).foregroundStyle(on ? p.pipDeep : p.soft).contentTransition(.symbolEffect(.replace)).frame(width: 44, height: 44)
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
            let word = slot.state == .upcoming ? "Take early" : "Taken"
            let n = pending.count
            GlassEffectContainer {
                VStack(spacing: 10) {
                    Primary(chosen.count < n ? "\(word), \(chosen.count) of \(n)" : n == 1 ? word : n == 2 ? "\(word), both" : "\(word), all \(n)", icon: "checkmark") {
                        finish(take(store.state.book, chosen, slot.label))
                    }
                    .disabled(chosen.isEmpty)
                    HStack(spacing: 10) {
                        Quiet("Snooze") { finish(snooze(store.state.book, slot.group, minutes: 10)) }.accessibilityLabel("Snooze for 10 minutes")
                        Quiet("Log time") { late = true }.accessibilityLabel("Log at another time").disabled(chosen.isEmpty)
                        Quiet("Skip") { finish(skip(store.state.book, chosen, slot.label)) }.disabled(chosen.isEmpty)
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
