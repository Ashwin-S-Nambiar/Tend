import SwiftUI

struct TodayView: View {
    var t: TodayModel
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var held: String?
    @State private var width: CGFloat = 390
    @Environment(\.palette) private var p
    @Environment(\.roomy) private var regular
    @Environment(\.verticalSizeClass) private var tall

    private var focus: Slot? { held.flatMap { k in t.slots.first { $0.key == k } } ?? t.focus }

    var body: some View {
        NavigationStack {
            Group {
                if t.meds.isEmpty { empty } else if t.night, held == nil { NightView(t: t) } else { day }
            }
            .background { if !t.night || held != nil { p.milk.ignoresSafeArea() } }
            .background { TabGlide() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add medicine", image: .icPlus) { router.show(.add) }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var roomy: Bool { regular && width > 640 }
    private var side: CGFloat { roomy && width > 900 ? width > 1200 ? 380 : 320 : 0 }

    private var day: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 20) {
                if land { hero.modifier(Arrive()).frame(width: width * 0.4) }
                VStack(spacing: 22) {
                    TravelCard()
                    if !land { hero.modifier(Arrive()) }
                    lists
                }
                .frame(maxWidth: roomy ? .infinity : 760)
                if side > 0 { panel.modifier(Arrive()).frame(width: side) }
            }
            .column(1320)
            .padding(.horizontal, roomy ? 28 : 16).padding(.top, 12).padding(.bottom, 32)
        }
        .modifier(TopInset(on: regular))
        .page(greeting(hour(t.now), name: store.settings.name), subtitle)
    }

    private var land: Bool { tall == .compact && !roomy }

    @ViewBuilder private var hero: some View {
        if let focus { DueCard(slot: focus, meds: t.meds, big: roomy, take: take) } else { AllDoneCard(t: t) }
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

    private var grid: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 10), count: roomy ? 2 : 1) }

    @ViewBuilder private var lists: some View {
        let next = held == nil ? nil : t.focus?.key
        let coming = Set(t.later.map(\.key) + [next].compactMap(\.self)).subtracting([focus?.key].compactMap(\.self))
        let later = t.slots.filter { coming.contains($0.key) }
        let past = t.past.filter { $0.key != focus?.key }
        if !t.missed.isEmpty { MissedList(slots: t.missed, today: t.today, columns: grid).modifier(Arrive()) }
        if !later.isEmpty { section("Later today") { seats(later) } }
        if side == 0 {
            if !t.prn.isEmpty { section("When needed") { ForEach(t.prn) { PrnCard(row: $0).modifier(Arrive()) } } }
            if store.settings.refillAlerts, !t.low.isEmpty { section("Running low") { ForEach(t.low) { LowCard(row: $0).modifier(Arrive()) } } }
            if !t.courses.isEmpty { section("Courses") { ForEach(t.courses) { CourseCard(row: $0).modifier(Arrive()) } } }
        }
        if !past.isEmpty { section("Earlier today") { seats(past) } }
        if roomy {
            VStack(spacing: 10) {
                Heading("Your medicines")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) { ForEach(t.meds) { MedTile(med: $0, today: t.today) } }
            }
            .modifier(Arrive())
        }
    }

    private func seats(_ slots: [Slot]) -> some View {
        ForEach(slots.enumerated().map { Seat(id: roomy ? "\($0.offset) \($0.element.key)" : $0.element.key, slot: $0.element) }) { seat in
            SlotRow(slot: seat.slot, meds: t.meds).modifier(Arrive()).transition(.opacity)
        }
    }

    private func section(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: 10) {
            Heading(title).modifier(Arrive())
            LazyVGrid(columns: grid, spacing: 10) { rows() }
        }
    }

    private func side(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: 10) {
            Heading(title)
            rows()
        }
        .padding(.top, 10)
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
            if !t.prn.isEmpty { side("When needed") { ForEach(t.prn) { PrnCard(row: $0) } } }
            if store.settings.refillAlerts, !t.low.isEmpty { side("Running low") { ForEach(t.low) { LowCard(row: $0) } } }
            if !t.courses.isEmpty { side("Courses") { ForEach(t.courses) { CourseCard(row: $0) } } }
        }
    }

    private var empty: some View {
        ScrollView {
            VStack(spacing: 14) {
                Pip(.hello, size: 168, poke: true).modifier(Landing(mood: .hello))
                Text("Nothing to tend yet").font(.display(28, relativeTo: .title)).oneLine().accessibilityAddTraits(.isHeader)
                Text("Add what you take and when, and Pip will keep the day in order.").foregroundStyle(p.soft).multilineTextAlignment(.center).frame(maxWidth: 320)
                Primary("Add a medicine", icon: .icPlus, wide: false) { router.show(.add) }.padding(.top, 8)
            }
            .padding(24).frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
        }
    }
}

private struct Seat: Identifiable {
    var id: String
    var slot: Slot
}

struct DueCard: View {
    var slot: Slot
    var meds: [Medicine]
    var big = false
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
        let behind = slot.state == .due ? minutesLate(slot.key, router.now) : 0
        let overdue = behind > 30
        let one = meds.find(slot.doses[0].medId)?.name ?? "your medicine"
        let night = slot.scene == .night
        let q = night ? Palette.dark : p
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Note(meta).font(.display(15, .semibold)).opacity(0.8)
                    Text(slot.isDue ? "Time for \(n == 1 ? one : plural(n, "medicine"))" : n == 1 ? one : plural(n, "medicine"))
                        .font(.display(big ? 32 : 26, relativeTo: .title2)).noteLines().accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 6)
                .id(slot.key).transition(.swap)
                Spacer(minLength: 0)
                Pip(open.isEmpty ? .taken : overdue ? .nudge : due ? .due : .idle, size: big ? 128 : 92, poke: true).modifier(Landing(mood: open.isEmpty ? .taken : overdue ? .nudge : due ? .due : .idle))
            }
            GlassEffectContainer {
                VStack(spacing: 8) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: big && n > 1 ? 2 : 1), spacing: 8) { ForEach(slot.doses, id: \.self) { d in
                        if let med = meds.find(d.medId) {
                            let c = courseDay(med, slot.day)
                            Button { router.show(.dose(slot.key)) } label: {
                                MedRow(med, amount: d.amount, state: doseState(store.logs, d, nk), note: c?.total.map { "day \(c!.n) of \($0)" })
                                    .padding(10).background(night ? .white.opacity(0.1) : q.card, in: .rect(cornerRadius: 20))
                            }
                            .buttonStyle(Pressable())
                            .contentShape(.contextMenuPreview, .rect(cornerRadius: 20))
                            .contextMenu { if doseState(store.logs, d, nk).pending { doseMenu(d, med) } }
                            .transition(.swap)
                        }
                    } }
                    HStack(spacing: 10) {
                        Primary(open.isEmpty ? "Taken" : slot.isDue ? takeLabel(open.count) : "Take early", icon: .icCheck, wide: !big, least: 220) { take(slot, nil) }
                            .allowsHitTesting(!open.isEmpty)
                        if big {
                            Quiet("Snooze", wide: false, tone: q.card) { router.act(snooze(store.state.book, slot.group, minutes: 10)) }.accessibilityLabel("Snooze for 10 minutes")
                            Quiet("Skip", wide: false, tone: q.card) { router.act(skip(store.state.book, open, slot.label)) }
                        }
                        Menu {
                            Button("Snooze 10 min", image: .icSnooze) { router.act(snooze(store.state.book, slot.group, minutes: 10)) }
                            Button("Snooze 30 min", image: .icSnooze) { router.act(snooze(store.state.book, slot.group, minutes: 30)) }
                            Button("Log another time", image: .icLogtime) { late = true }
                            Button("Choose medicines", image: .icList) { router.show(.dose(slot.key)) }
                            Divider()
                            Button(open.count > 1 ? "Skip all" : "Skip", image: .icSkip, role: .destructive) { router.act(skip(store.state.book, open, slot.label)) }.tint(.red)
                        } label: {
                            Glyph(.icMore, size: 22).foregroundStyle(q.pipInk).frame(width: 30, height: 38)
                        }
                        .buttonStyle(.glass(.regular.tint(q.card))).buttonBorderShape(.circle).accessibilityLabel("More options")
                    }
                    .padding(.top, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if behind >= 15, !open.isEmpty {
                        Quiet("Took \(open.count == 1 ? "it" : "them") at \(fmtTime(slot.key))", icon: .icLogtime, wide: !big, least: 220, tone: q.card) {
                            router.act(takeOnTime(store.state.book, open, slot.label))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(big ? 22 : 16)
        .background { SceneArt(scene: slot.scene).modifier(Hero(scene: slot.scene)) }
        .clipShape(.rect(cornerRadius: 30))
        .foregroundStyle(q.ink)
        .environment(\.palette, q)
        .environment(\.colorScheme, night || p.isDark ? .dark : .light)
        .sheet(isPresented: $late) {
            TimePicker(title: "When did you take \(n == 1 ? "it" : "them")?", day: slot.day, due: slot.key, time: dueTime(slot.key)) { take(slot, "\(slot.day)T\($0)") }
        }
    }

    @ViewBuilder private func doseMenu(_ d: Dose, _ med: Medicine) -> some View {
        Button("Taken", image: .icCheck) { router.act(Tend.take(store.state.book, [d], med.name)) }
        Button("Skip", image: .icSkip, role: .destructive) { router.act(skip(store.state.book, [d], slot.label)) }.tint(.red)
    }

    private var meta: String {
        if slot.state == .snoozed, let until = slot.until { return "\(slot.label) · snoozed to \(fmtTime(until))" }
        if !Clock.keepingHome, let gap = fmtGap(slot.key, router.now) { return "\(slot.label) · \(fmtTime(slot.key)) · \(gap)" }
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
            HStack { Spacer(); Pip(.done, size: 104, poke: true).modifier(Landing(mood: .done)) }
            Text(t.missed.isEmpty ? "All done for now" : "Nothing due right now").font(.display(26, relativeTo: .title2)).oneLine().accessibilityAddTraits(.isHeader)
            if let next = upNext(t) { Text(next).foregroundStyle(p.soft).padding(.trailing, 72) }
        }
        .padding(20)
        .background { SceneArt(scene: .evening).modifier(Hero(scene: .evening)) }
        .clipShape(.rect(cornerRadius: 30))
    }
}

struct NightView: View {
    var t: TodayModel
    @Environment(\.roomy) private var roomy

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Pip(.sleep, size: 184, poke: true, label: "Pip asleep").modifier(Landing(mood: .sleep))
                Text("All done for today").font(.display(32, relativeTo: .largeTitle)).oneLine().accessibilityAddTraits(.isHeader)
                Text("\(t.progress.done) of \(t.progress.total) logged. \(upNext(t) ?? "") Sleep well.")
                    .foregroundStyle(Palette.dark.soft).multilineTextAlignment(.center).frame(maxWidth: 330)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { choices }
                    VStack(spacing: 10) { choices }
                }
                .padding(.top, 8)
            }
            .padding(24).frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center)
        }
        .night()
        .background { SceneArt(scene: .night).environment(\.palette, .dark).ignoresSafeArea() }
        .toolbarColorScheme(.dark, for: .navigationBar, .tabBar)
        .onAppear {
            Feels.sound(.night)
            Router.shared.sky = roomy
        }
        .onChange(of: roomy) { Router.shared.sky = roomy }
        .onDisappear { Router.shared.sky = false }
    }

    @ViewBuilder private var choices: some View {
        if let first = t.missed.first {
            Quiet("Log \(plural(t.missed.reduce(0) { $0 + Store.shared.open($1, at: t.now).count }, "missed dose"))", wide: false) { Router.shared.show(.dose(first.key)) }
        }
        Quiet("See tomorrow", wide: false) { Router.shared.show(.dose("next")) }
    }
}

struct SlotRow: View {
    var slot: Slot
    var meds: [Medicine]
    @Environment(\.palette) private var p

    var body: some View {
        Button { Router.shared.show(.dose(slot.key)) } label: {
            HStack(spacing: 12) {
                SceneTile(slot: slot)
                VStack(alignment: .leading, spacing: 1) {
                    Text(slot.label).font(.display(17, .bold)).oneLine()
                    Text(slot.doses.compactMap { meds.find($0.medId)?.name }.joined(separator: ", ")).font(.ui(14)).foregroundStyle(p.soft).noteLines()
                }
                Spacer(minLength: 0)
                if slot.state == .done {
                    Tick(size: 28)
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

struct MissedList: View {
    var slots: [Slot]
    var today: String
    var columns: [GridItem]
    @State private var every = false
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let all = slots.flatMap { store.open($0, at: router.now) }
        VStack(spacing: 10) {
            HStack {
                Heading("Not logged yet")
                if slots.count > 1 {
                    Button("All taken") { router.act(takeOnTime(store.state.book, all, "All")) }
                        .font(.display(15, .bold)).foregroundStyle(p.pipInk).buttonStyle(.plain).fixedSize().padding(.trailing, 6)
                        .accessibilityHint("Logs each one at the time it was due")
                }
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(every ? slots : Array(slots.suffix(2))) { card($0).transition(.scale(scale: 0.96).combined(with: .opacity)) }
            }
            if slots.count > 2, !every {
                Button { withAnimation(.smooth(duration: 0.35)) { every = true } } label: {
                    Text("Show \(slots.count - 2) earlier").font(.display(15, .bold)).foregroundStyle(p.pipInk).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(Pressable())
            }
        }
        .animation(.smooth(duration: 0.35), value: slots.map(\.id))
    }

    private func card(_ slot: Slot) -> some View {
        let open = store.open(slot, at: router.now)
        return VStack(spacing: 10) {
            Button { router.show(.dose(slot.key)) } label: {
                HStack(spacing: 12) {
                    SceneTile(slot: slot)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(slot.label).font(.display(17, .bold)).oneLine()
                        Text(open.compactMap { store.meds.find($0.medId)?.name }.joined(separator: ", ")).font(.ui(14)).foregroundStyle(p.soft).noteLines()
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(fmtTime(slot.key)).font(.display(15, .bold)).monospacedDigit().oneLine()
                        Text(slot.day == today ? fmtGap(slot.key, router.now) ?? "today" : "yesterday").font(.ui(13)).foregroundStyle(p.soft).oneLine()
                    }
                    .layoutPriority(1)
                }
                .contentShape(.rect)
            }
            .buttonStyle(Pressable()).accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                small("Taken on time", .icCheck) { router.act(takeOnTime(store.state.book, open, slot.label)) }.foregroundStyle(p.pipInk)
                small("Skipped", nil) { router.act(skip(store.state.book, open, slot.label)) }.foregroundStyle(p.ink)
            }
        }
        .padding(10).background(p.card, in: .rect(cornerRadius: 24))
    }

    private func small(_ title: String, _ icon: ImageResource?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Glyph(icon, size: 19) }
                Text(title).font(.display(15, .bold)).oneLine()
            }
            .frame(maxWidth: .infinity, minHeight: 40).background(p.milk, in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(Pressable())
    }
}

struct MedTile: View {
    var med: Medicine
    var today: String
    @Environment(\.palette) private var p

    var body: some View {
        let info = stockInfo(med, Store.shared.routines, today)
        Button { Router.shared.medicine(med.id) } label: {
            VStack(alignment: .leading, spacing: 2) {
                PillChip(med, size: 46)
                NameLine(name: med.name, dose: doseText(med)).padding(.top, 8)
                Text(shortSchedule(med.schedule)).font(.ui(14)).foregroundStyle(p.soft).oneLine()
                Note(info.map { "\(fmtNum($0.count)) left" } ?? strengthText(med) ?? " ").font(.ui(14, info?.low == true ? .bold : .regular)).foregroundStyle(info?.low == true ? p.ink : p.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(14).background(p.card, in: .rect(cornerRadius: 22))
        }
        .buttonStyle(Pressable())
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
                .font(.display(15, .bold)).buttonStyle(.glass(.regular.tint(p.pipWash))).foregroundStyle(p.pipInk).disabled(st?.canTake != true).fixedSize()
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
            .font(.display(15, .bold)).buttonStyle(.glass(.regular.tint(p.pipWash))).foregroundStyle(p.pipInk).fixedSize()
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
                Text(row.med.name).font(.display(17, .bold)).noteLines()
                Note("\(fmtNum(row.info.count)) left · \(plural(row.info.days ?? 0, "day"))").font(.ui(14)).foregroundStyle(p.soft)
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
                        Text(row.med.name).font(.display(17, .bold)).noteLines()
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
                Label("You’re on \(b) time", image: .icGlobe).font(.display(18, .bold)).oneLine()
                Text("\(a) is \(gapText(zoneGap(home, here))) \(b). Doses now follow the clock here. If a medicine needs a steady gap, like insulin or the pill, keep \(a) time.")
                    .font(.ui(15)).foregroundStyle(p.soft)
                HStack(spacing: 10) {
                    Quiet("Use local") { store.settings { $0.travel.seen = here.identifier } }
                    Primary("Keep home") { store.settings { $0.travel.mode = "home"; $0.travel.seen = here.identifier } }
                }
            }
            .modifier(Arrive())
        }
    }
}
