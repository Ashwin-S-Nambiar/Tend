import SwiftUI

struct TodayView: View {
    var t: TodayModel
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var held: String?
    @State private var width: CGFloat = 390
    @Environment(\.palette) private var p

    private var focus: Slot? { held.flatMap { k in t.slots.first { $0.key == k } } ?? t.focus }

    var body: some View {
        NavigationStack {
            Group {
                if t.meds.isEmpty { empty } else if t.night, held == nil { NightView(t: t) } else { day }
            }
            .background { if !t.night || held != nil { p.milk.ignoresSafeArea() } }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add medicine", systemImage: "plus") { router.show(.add) }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var day: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 22) {
                    TravelCard()
                    if let focus { DueCard(slot: focus, meds: t.meds, take: take) } else { AllDoneCard(t: t) }
                    lists
                }
                .frame(maxWidth: 760)
                if width > 940 { panel.frame(width: 320) }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, width > 600 ? 28 : 16).padding(.bottom, 32)
        }
        .navigationTitle(greeting(hour(t.now)))
        .navigationSubtitle(subtitle)
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem(placement: .largeTitle) {
                Text(greeting(hour(t.now))).font(.display(28, .heavy)).foregroundStyle(p.ink).oneLine().accessibilityAddTraits(.isHeader).frame(maxWidth: .infinity, alignment: .leading)
            }
            ToolbarItem(placement: .largeSubtitle) {
                Text(subtitle).font(.ui(14, .medium)).foregroundStyle(p.soft).oneLine().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var subtitle: String {
        let travel = store.settings.travel
        let day = fmtDay(t.today, "EEEE, d MMMM")
        return Clock.keepingHome ? "\(zoneName(travel.home)) time · \(fmtHere(t.now)) here" : day
    }

    private func take(_ slot: Slot, _ at: String?) {
        held = slot.key
        router.act(Tend.take(store.state.book, store.open(slot, at: t.now), slot.label, at: at ?? nowKey()))
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.smooth(duration: 0.4)) { held = nil }
        }
    }

    private var grid: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 10), count: width > 700 && width < 940 || width > 1200 ? 2 : 1) }

    @ViewBuilder private var lists: some View {
        let later = t.later.filter { $0.key != focus?.key }
        let past = t.past.filter { $0.key != focus?.key }
        if !later.isEmpty { section("Later today") { ForEach(later) { SlotRow(slot: $0, meds: t.meds) } } }
        if !t.prn.isEmpty { section("When needed") { ForEach(t.prn) { PrnCard(row: $0) } } }
        if width <= 940 {
            if store.settings.refillAlerts, !t.low.isEmpty { section("Running low") { ForEach(t.low) { LowCard(row: $0) } } }
            if !t.courses.isEmpty { section("Courses") { ForEach(t.courses) { CourseCard(row: $0) } } }
        }
        if !past.isEmpty { section("Earlier today") { ForEach(past) { SlotRow(slot: $0, meds: t.meds) } } }
    }

    private func section(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: 10) {
            Heading(title)
            LazyVGrid(columns: grid, spacing: 10) { rows() }
        }
    }

    private var panel: some View {
        VStack(spacing: 12) {
            Card {
                Text("This week").font(.display(18, .bold))
                HStack(spacing: 6) {
                    ForEach(calendarWeek(store.meds, store.routines, store.logs, t.now)) { d in
                        VStack(spacing: 6) {
                            Text(fmtDay(d.day, "EEEEE")).font(.ui(13, d.today ? .bold : .medium)).foregroundStyle(d.today ? p.ink : p.soft)
                            Ring(day: d)
                        }
                        .accessibilityElement().accessibilityLabel("\(fmtDay(d.day, "EEEE")), \(d.done) of \(d.total) logged")
                    }
                }
            }
            if store.settings.refillAlerts { ForEach(t.low) { LowCard(row: $0) } }
            ForEach(t.courses) { CourseCard(row: $0) }
        }
        .padding(.top, 4)
    }

    private var empty: some View {
        ScrollView {
            VStack(spacing: 14) {
                Pip(.hello, size: 168, poke: true)
                Text("Nothing to tend yet").font(.display(28, relativeTo: .title)).oneLine().accessibilityAddTraits(.isHeader)
                Text("Add what you take and when, and Pip will keep the day in order.").foregroundStyle(p.soft).multilineTextAlignment(.center).frame(maxWidth: 320)
                Primary("Add a medicine", icon: "plus", wide: false) { router.show(.add) }.padding(.top, 8)
            }
            .padding(24).frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
        }
    }
}

struct DueCard: View {
    var slot: Slot
    var meds: [Medicine]
    var take: (Slot, String?) -> Void
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var late = false
    @Environment(\.palette) private var p
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        let nk = nowKey(router.now)
        let open = store.open(slot, at: router.now)
        let n = slot.doses.count
        let due = slot.state == .due
        let overdue = due && router.now.timeIntervalSince(dueDate(slot.key)) > 1800
        let one = meds.find(slot.doses[0].medId)?.name ?? "your medicine"
        let night = slot.scene == .night
        let q = night ? Palette.dark : p
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(meta).font(.display(15, .semibold)).opacity(0.8).oneLine()
                    Text(slot.isDue ? "Time for \(n == 1 ? one : plural(n, "medicine"))" : n == 1 ? one : plural(n, "medicine"))
                        .font(.display(26, relativeTo: .title2)).oneLine(0.6).accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 6)
                Spacer(minLength: 0)
                Pip(open.isEmpty ? .taken : overdue ? .nudge : due ? .due : .idle, size: 92, poke: true)
            }
            GlassEffectContainer {
                VStack(spacing: 8) {
                    ForEach(slot.doses, id: \.self) { d in
                        if let med = meds.find(d.medId) {
                            let c = courseDay(med, slot.day)
                            Button { router.show(.dose(slot.key)) } label: {
                                MedRow(med, amount: d.amount, state: doseState(store.logs, d, nk), note: c?.total.map { "day \(c!.n) of \($0)" })
                                    .padding(10).background(night ? .white.opacity(0.1) : q.card, in: .rect(cornerRadius: 20))
                            }
                            .buttonStyle(Pressable())
                            .contentShape(.contextMenuPreview, .rect(cornerRadius: 20))
                            .contextMenu { if doseState(store.logs, d, nk).pending { doseMenu(d, med) } }
                        }
                    }
                    HStack(spacing: 10) {
                        Primary(open.isEmpty ? "Taken" : slot.isDue ? takeLabel(open.count) : "Take early", icon: "checkmark") { take(slot, nil) }
                            .disabled(open.isEmpty)
                        Menu {
                            Button("Snooze 10 min", systemImage: "clock") { router.act(snooze(store.state.book, slot.group, minutes: 10)) }
                            Button("Snooze 30 min", systemImage: "clock") { router.act(snooze(store.state.book, slot.group, minutes: 30)) }
                            Button("Taken at another time", systemImage: "clock.arrow.circlepath") { late = true }
                            Button("Choose medicines", systemImage: "checklist") { router.show(.dose(slot.key)) }
                            Divider()
                            Button(open.count > 1 ? "Skip all" : "Skip", systemImage: "forward", role: .destructive) { router.act(skip(store.state.book, open, slot.label)) }
                        } label: {
                            Image(systemName: "ellipsis").font(.system(size: 18, weight: .bold)).foregroundStyle(q.ink).frame(width: 26, height: 34)
                        }
                        .buttonStyle(.glass).buttonBorderShape(.circle).accessibilityLabel("More options")
                    }
                    .padding(.top, 6)
                }
            }
        }
        .padding(16)
        .background { SceneArt(scene: slot.scene) }
        .clipShape(.rect(cornerRadius: 30))
        .foregroundStyle(q.ink)
        .environment(\.palette, q)
        .environment(\.colorScheme, night || p.isDark ? .dark : .light)
        .sheet(isPresented: $late) {
            TimePicker(title: "When did you take \(n == 1 ? "it" : "them")?", day: slot.day, due: slot.key, time: dueTime(slot.key)) { take(slot, "\(slot.day)T\($0)") }
        }
    }

    @ViewBuilder private func doseMenu(_ d: Dose, _ med: Medicine) -> some View {
        Button("Taken", systemImage: "checkmark") { router.act(Tend.take(store.state.book, [d], med.name)) }
        Button("Skip", systemImage: "forward", role: .destructive) { router.act(skip(store.state.book, [d], slot.label)) }
    }

    private var meta: String {
        if slot.state == .snoozed, let until = slot.until { return "\(slot.label) · snoozed to \(fmtTime(until))" }
        return "\(slot.label) · \(slot.state == .due ? "due" : "at") \(fmtTime(slot.key))\(Clock.keepingHome ? ", \(fmtHere(slot.key)) here" : "")"
    }
}

private func upNext(_ t: TodayModel) -> String? {
    guard let next = t.next, let first = t.meds.find(next.doses[0].medId) else { return nil }
    let more = next.doses.count > 1 ? " and \(next.doses.count - 1) more" : ""
    return "Next up: \(first.name)\(more) at \(fmtTime(next.key))\(relDayAfterTime(next.day, t.today))."
}

struct AllDoneCard: View {
    var t: TodayModel
    @Environment(\.palette) private var p

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack { Spacer(); Pip(.done, size: 104, poke: true) }
            Text("All done for now").font(.display(26, relativeTo: .title2)).oneLine().accessibilityAddTraits(.isHeader)
            if let next = upNext(t) { Text(next).foregroundStyle(p.soft).padding(.trailing, 72) }
        }
        .padding(20)
        .background { SceneArt(scene: .evening) }
        .clipShape(.rect(cornerRadius: 30))
    }
}

struct NightView: View {
    var t: TodayModel

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Pip(.sleep, size: 184, poke: true, label: "Pip asleep")
                Text("All done for today").font(.display(32, relativeTo: .largeTitle)).oneLine().accessibilityAddTraits(.isHeader)
                Text("\(t.progress.done) of \(t.progress.total) logged. \(upNext(t) ?? "") Sleep well.")
                    .foregroundStyle(Palette.dark.soft).multilineTextAlignment(.center).frame(maxWidth: 330)
                Quiet("See tomorrow", wide: false) { Router.shared.show(.dose("next")) }.padding(.top, 8)
            }
            .padding(24).frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
        }
        .night()
        .background { SceneArt(scene: .night).environment(\.palette, .dark).ignoresSafeArea() }
        .toolbarColorScheme(.dark, for: .navigationBar, .tabBar)
        .onAppear { Feels.sound(.night) }
    }
}

struct SlotRow: View {
    var slot: Slot
    var meds: [Medicine]
    @Environment(\.palette) private var p

    var body: some View {
        Button { Router.shared.show(.dose(slot.key)) } label: {
            HStack(spacing: 12) {
                SceneIcon(scene: slot.scene).frame(width: 46, height: 46).background(p.tile(slot.scene), in: .rect(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 1) {
                    Text(slot.label).font(.display(17, .bold)).oneLine()
                    Text(slot.doses.compactMap { meds.find($0.medId)?.name }.joined(separator: ", ")).font(.ui(14)).foregroundStyle(p.soft).oneLine()
                }
                Spacer(minLength: 0)
                if slot.state == .done {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(p.pipInk).frame(width: 28, height: 28).background(p.pipWash, in: .circle)
                        .accessibilityLabel("Logged")
                } else {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(fmtTime(slot.until ?? slot.key)).font(.display(15, .bold)).monospacedDigit().oneLine()
                        if slot.state == .unlogged || slot.state == .snoozed {
                            Text(slot.state == .unlogged ? "not logged" : "snoozed").font(.ui(13)).foregroundStyle(p.soft).oneLine()
                        }
                    }
                    .layoutPriority(1)
                }
            }
            .padding(10).padding(.trailing, 6).background(p.card, in: .rect(cornerRadius: 22))
        }
        .buttonStyle(Pressable())
        .accessibilityElement(children: .combine)
    }
}

struct PrnCard: View {
    var row: PrnRow
    @Environment(\.palette) private var p

    var body: some View {
        let st = row.state
        let note: String? = st?.full == true ? "\(st!.todayCount) today, the most" : st?.nextAt.map { "next from \(fmtTime($0))" } ?? ((st?.todayCount ?? 0) > 0 ? "\(st!.todayCount) today" : nil)
        HStack(spacing: 8) {
            MedRow(row.med, note: note, food: false)
            Button("Take") { Router.shared.act(takePrn(Store.shared.state.book, row.med)) }
                .font(.display(15, .bold)).buttonStyle(.glass).foregroundStyle(p.ink).disabled(st?.canTake != true).fixedSize()
                .accessibilityLabel("Take \(row.med.name) now")
        }
        .padding(10).padding(.trailing, 2).background(p.card, in: .rect(cornerRadius: 22))
    }
}

struct RefillButton: View {
    var med: Medicine
    @Environment(\.palette) private var p

    var body: some View {
        Button("Refill") { Router.shared.act(refill(Store.shared.state.book, med)) }
            .font(.display(15, .bold)).buttonStyle(.glass).foregroundStyle(p.ink).fixedSize()
            .accessibilityLabel("Refill \(med.name)")
    }
}

struct LowCard: View {
    var row: StockRow
    @Environment(\.palette) private var p

    var body: some View {
        HStack(spacing: 12) {
            Pip(.low, size: 40).frame(width: 46, height: 46).background(p.noonWash, in: .rect(cornerRadius: 15))
            VStack(alignment: .leading, spacing: 1) {
                Text(row.med.name).font(.display(17, .bold)).oneLine()
                Text("\(fmtNum(row.info.count)) left · \(plural(row.info.days ?? 0, "day"))").font(.ui(14)).foregroundStyle(p.soft).oneLine()
            }
            Spacer(minLength: 0)
            RefillButton(med: row.med)
        }
        .padding(10).padding(.trailing, 2).background(p.card, in: .rect(cornerRadius: 22))
    }
}

struct CourseCard: View {
    var row: CourseRow
    @Environment(\.palette) private var p

    var body: some View {
        Button { Router.shared.medicine(row.med.id) } label: {
            HStack(spacing: 12) {
                PillChip(row.med, size: 46, tile: p.sunWash)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(row.med.name).font(.display(17, .bold)).oneLine()
                        Spacer(minLength: 4)
                        Text("Day \(row.day.n) of \(row.day.total ?? 0)").font(.ui(14)).foregroundStyle(p.soft).oneLine()
                    }
                    ProgressView(value: Double(min(row.day.n, row.day.total ?? 1)), total: Double(row.day.total ?? 1)).tint(p.sun)
                }
            }
            .padding(10).padding(.trailing, 6).background(p.card, in: .rect(cornerRadius: 22))
        }
        .buttonStyle(Pressable())
    }
}

struct TravelCard: View {
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let t = store.settings.travel
        let here = Clock.deviceZone()
        if !t.keepHome, t.home != here.identifier, t.seen != here.identifier, let home = TimeZone(identifier: t.home) {
            let (a, b) = (zoneName(t.home), zoneName(here.identifier))
            Card {
                Label("You’re on \(b) time", systemImage: "globe").font(.display(18, .bold)).oneLine()
                Text("\(a) is \(gapText(zoneGap(home, here))) \(b). Doses now follow the clock here. If a medicine needs a steady gap, like insulin or the pill, keep \(a) time.")
                    .font(.ui(15)).foregroundStyle(p.soft)
                HStack(spacing: 10) {
                    Quiet("Use local") { store.settings { $0.travel.seen = here.identifier } }
                    Primary("Keep home") { store.settings { $0.travel.mode = "home"; $0.travel.seen = here.identifier } }
                }
            }
        }
    }
}
