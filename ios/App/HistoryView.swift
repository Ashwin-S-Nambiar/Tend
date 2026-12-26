import Charts
import SwiftUI

struct HistoryView: View {
    @State private var router = Router.shared
    @State private var store = Store.shared
    @State private var editing: LogEntry?
    @Environment(\.palette) private var p
    @Environment(\.roomy) private var roomy

    var body: some View {
        let today = dayKey(router.now)
        let period = router.filter.period(today)
        let all = entries(store.meds, store.routines, store.logs, period, router.now)
        let mine = router.filter.med.map { id in all.filter { $0.medId == id } } ?? all
        NavigationStack(path: $router.history) {
            HStack(spacing: 0) {
                if roomy {
                    HistoryList(part: .summary, today: today, period: period, all: all, mine: mine, editing: $editing).containerRelativeFrame(.horizontal) { w, _ in min(w * 0.44, 520) }
                    HistoryList(part: .days, today: today, period: period, all: all, mine: mine, editing: $editing)
                } else {
                    HistoryList(part: .all, today: today, period: period, all: all, mine: mine, editing: $editing)
                }
            }
                .background(p.milk)
                .page("History")
                .toolbar { toolbar(today, period, mine) }
                .navigationDestination(for: String.self) { DayPage(day: $0, editing: $editing) }
        }
        .sheet(item: $editing) { EntrySheet(entry: $0) }
    }

    @ToolbarContentBuilder private func toolbar(_ today: String, _ period: Period, _ mine: [LogEntry]) -> some ToolbarContent {
        ToolbarItem {
            Menu("Medicine", systemImage: router.filter.med == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill") {
                Picker("Medicine", selection: $router.filter.med) {
                    Text("All medicines").tag(String?.none)
                    ForEach(store.meds) { Text($0.name).tag(Optional($0.id)) }
                }
            }
        }
        ToolbarItem {
            Menu("Share this period", systemImage: "square.and.arrow.up") {
                ShareLink("As a spreadsheet", item: SharedText(name: "tend-\(period.from)-to-\(period.to).csv", text: historyCsv(store.meds, mine)), preview: SharePreview("Medicine history"))
                ShareLink("As text", item: historyText(mine, period, today))
            }
        }
    }
}

struct SharedText: Transferable {
    var name: String
    var text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .data) { s in
            let url = URL.temporaryDirectory.appending(path: s.name)
            try Data(s.text.utf8).write(to: url)
            return SentTransferredFile(url)
        }
    }
}

private enum HistoryPart { case all, summary, days }

private struct HistoryList: View {
    var part: HistoryPart
    var today: String
    var period: Period
    var all: [LogEntry]
    var mine: [LogEntry]
    @Binding var editing: LogEntry?
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let f = router.filter
        let shown = mine.filter { f.status == nil ? $0.status != .ahead : $0.status == f.status }
        let days = Dictionary(grouping: shown, by: \.day).sorted { $0.key > $1.key }
        List {
            if part != .days { Section {
                VStack(spacing: 16) {
                    Picker("Time period", selection: $router.filter.span.animation(.smooth)) { ForEach(HistorySpan.allCases) { Text($0.rawValue).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden()
                    if f.span == .dates { dates } else { stepper }
                    overview
                }
                .padding(.vertical, 6).listRowBackground(p.card)
            }
            Section {
                HStack(spacing: 10) { ForEach([EntryStatus.taken, .skipped, .missed], id: \.self) { count($0) } }
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            .listSectionMargins(.vertical, 0) }
            if part != .summary { if let med = f.med.flatMap(store.meds.find) {
                Section {
                    HStack(spacing: 12) {
                        PillChip(med, size: 36)
                        Text(med.name).font(.display(16, .bold)).oneLine()
                        Spacer()
                        Button("Show all") { withAnimation(.smooth) { router.filter.med = nil } }.font(.display(15, .bold)).foregroundStyle(p.pipInk).buttonStyle(.plain)
                    }
                    .listRowBackground(p.card)
                }
            }
            if days.isEmpty {
                VStack(spacing: 8) {
                    Pip(.idle, size: 80, poke: true)
                    Text(f.status == .missed ? "Nothing left unlogged here." : "Nothing logged in this period.").foregroundStyle(p.soft)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 20).listRowBackground(Color.clear)
            }
            ForEach(days, id: \.key) { day, list in
                Section {
                    ForEach(list) { EntryRow(entry: $0, editing: $editing) }
                } header: {
                    Button { router.history = [day] } label: {
                        HStack {
                            Text((0...1).contains(dayDiff(day, today)) ? relDay(day, today).capitalizedFirst : fmtDay(day, "EEEE, d MMMM")).font(.display(16, .bold)).oneLine()
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(p.soft).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityHint("Opens this day")
                }
            }
            }
            if part != .days, f.med == nil { byMedicine }
        }
        .listStyle(.insetGrouped).listSectionSpacing(14)
        .scrollContentBackground(.hidden).background(p.milk)
        .modifier(ListSides()).modifier(TopInset(on: part != .all, rest: 8, lift: part == .days ? 0 : 28))
    }

    private var dates: some View {
        let from = Binding(get: { period.from }, set: { router.filter.from = $0 })
        let to = Binding(get: { period.to }, set: { router.filter.to = $0 })
        return VStack(spacing: 6) {
            DatePicker("From", selection: from.asDay, in: ...date(of: period.to), displayedComponents: .date)
            DatePicker("To", selection: to.asDay, in: date(of: period.from)...date(of: today), displayedComponents: .date)
        }
        .datePickerStyle(.compact)
    }

    private var stepper: some View {
        let f = router.filter
        let title = f.span == .month ? fmtDay(period.from, "MMMM yyyy") : f.back == 0 ? (f.span == .week ? "Last 7 days" : "Last 3 months") : "\(fmtDay(period.from, "d MMM")) to \(fmtDay(period.to, "d MMM"))"
        func step(_ icon: String, _ label: String, _ by: Int) -> some View {
            Button(label, systemImage: icon) { withAnimation(.smooth) { router.filter.back += by }; Feels.tick() }
                .labelStyle(.iconOnly).font(.system(size: 15, weight: .bold)).frame(width: 44, height: 44).contentShape(.rect).buttonStyle(.plain).foregroundStyle(p.ink)
        }
        return HStack {
            step("chevron.left", "Earlier", 1)
            Text(title).font(.display(17, .bold)).oneLine().frame(maxWidth: .infinity).contentTransition(.numericText())
            step("chevron.right", "Later", -1).disabled(f.back == 0).opacity(f.back == 0 ? 0.25 : 1)
        }
    }

    private func summary(_ d: String, _ list: [LogEntry]) -> WeekDay {
        WeekDay(day: d, future: d > today, today: d == today, total: list.count, done: list.filter { $0.status == .taken || $0.status == .skipped }.count)
    }

    @ViewBuilder private var overview: some View {
        let byDay = Dictionary(grouping: mine.filter { !$0.prn }, by: \.day)
        switch router.filter.span {
        case .week:
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    let key = addDays(period.from, i)
                    let d = summary(key, byDay[key] ?? [])
                    dayButton(d) {
                        VStack(spacing: 6) {
                            Text(fmtDay(key, "EEE")).font(.ui(13, d.today ? .bold : .medium)).foregroundStyle(d.today ? p.ink : p.soft).oneLine()
                            Ring(day: d).frame(maxWidth: 46)
                            Text(fmtDay(key, "d")).font(.ui(13)).foregroundStyle(p.soft)
                        }
                    }
                }
            }
        case .month:
            let lead = (weekday(period.from) + 6) % 7
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
                ForEach(0..<7, id: \.self) { i in Text(fmtDay(addDays("2026-10-19", i), "EEEEE")).font(.ui(12, .semibold)).foregroundStyle(p.soft).accessibilityHidden(true) }
                ForEach(-lead..<period.days, id: \.self) { i in
                    if i < 0 { Color.clear.frame(height: 42) } else {
                        let key = addDays(period.from, i)
                        let d = summary(key, byDay[key] ?? [])
                        dayButton(d) {
                            ZStack {
                                if d.total > 0, !d.future { Ring(day: d, stroke: 3) }
                                Text("\(i + 1)").font(.ui(13, d.today ? .bold : .medium)).foregroundStyle(d.total == 0 ? p.soft : p.ink)
                            }
                            .frame(maxWidth: 38).frame(height: 42).opacity(d.future ? 0.35 : 1)
                        }
                    }
                }
            }
        case .quarter, .dates: chart(byDay)
        }
    }

    private func dayButton(_ d: WeekDay, @ViewBuilder _ label: () -> some View) -> some View {
        Button { router.history = [d.day] } label: { label().frame(maxWidth: .infinity).contentShape(.rect) }
            .buttonStyle(Pressable()).disabled(d.future)
            .accessibilityLabel("\(fmtDay(d.day, "EEEE, d MMMM")), \(d.total == 0 ? "nothing scheduled" : "\(d.done) of \(d.total) logged")")
    }

    private func chart(_ byDay: [String: [LogEntry]]) -> some View {
        let step = period.days <= 31 ? 1 : 7
        let bars = stride(from: 0, to: period.days, by: step).map { i in
            (day: addDays(period.from, i), tally: Tally((i..<min(period.days, i + step)).flatMap { byDay[addDays(period.from, $0)] ?? [] }))
        }
        return VStack(alignment: .leading, spacing: 6) {
            Chart(bars, id: \.day) { b in
                BarMark(x: .value("From", date(of: b.day), unit: step == 1 ? .day : .weekOfYear), y: .value("Taken", b.tally.percent ?? 0))
                    .foregroundStyle(p.pip).cornerRadius(4)
                    .accessibilityLabel(fmtDay(b.day, "d MMMM")).accessibilityValue("\(b.tally.percent ?? 0)% taken")
            }
            .chartYScale(domain: 0...100)
            .chartYAxis { AxisMarks(values: [0, 50, 100]) { v in AxisGridLine(); AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%").font(.ui(11)) } } }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { v in AxisValueLabel(format: .dateTime.day().month(.abbreviated), centered: false).font(.ui(11)) } }
            .frame(height: 130)
            Text(step == 7 ? "Share taken, by week" : "Share taken, by day").font(.ui(12)).foregroundStyle(p.soft).oneLine()
        }
    }

    private func count(_ s: EntryStatus) -> some View {
        let on = router.filter.status == s
        return Button {
            Feels.tick()
            withAnimation(.smooth) { router.filter.status = on ? nil : s }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Tally(mine)[s])").font(.display(28, relativeTo: .title)).contentTransition(.numericText()).oneLine()
                HStack(spacing: 5) {
                    StatusDot(status: s)
                    Text(s.rawValue).font(.ui(13, .semibold)).foregroundStyle(p.soft).oneLine()
                }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? p.pipWash : p.card, in: .rect(cornerRadius: 22))
            .overlay { if on { RoundedRectangle(cornerRadius: 22).strokeBorder(p.pip, lineWidth: 2) } }
        }
        .buttonStyle(Pressable()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var byMedicine: some View {
        let meds = store.meds.active.filter { !$0.schedule.isPrn }
        if !meds.isEmpty {
            Section {
                ForEach(meds) { m in
                    let t = Tally(all.filter { $0.medId == m.id })
                    Button { withAnimation(.smooth) { router.filter.med = m.id } } label: {
                        HStack(spacing: 12) {
                            PillChip(m)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(m.name).font(.ui(16, .semibold)).oneLine()
                                    Spacer(minLength: 8)
                                    Text(t.percent == nil ? "Nothing due" : "\(t.taken) of \(t.total)").font(.ui(14)).foregroundStyle(p.soft).oneLine()
                                }
                                ProgressView(value: Double(t.percent ?? 0), total: 100).tint(p.pip)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain).listRowBackground(p.card)
                }
            } header: { Text("By medicine").font(.display(16, .bold)).foregroundStyle(p.soft) }
        }
    }
}

struct EntryRow: View {
    var entry: LogEntry
    @Binding var editing: LogEntry?
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let med = store.meds.find(entry.medId)
        let drift = entry.prn || entry.status != .taken ? "" : entry.at.flatMap { fmtDrift(entry.due, $0) }.map { " · \($0)" } ?? ""
        Button { editing = entry } label: {
            HStack(spacing: 12) {
                if let med { PillChip(med) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.name).font(.ui(16, .semibold)).oneLine()
                    Text("\(med.map { medicineDose($0, entry.amount) } ?? "") · \(entry.prn ? "when needed" : "due \(fmtTime(entry.due))")\(drift)").font(.ui(13)).foregroundStyle(p.soft).oneLine()
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(entry.status.rawValue).font(.ui(14, .semibold)).foregroundStyle(entry.status == .taken ? p.pipInk : p.soft).oneLine()
                    if entry.status == .taken, let at = entry.at { Text(fmtTime(at)).font(.ui(13)).foregroundStyle(p.soft).oneLine() }
                }
                .layoutPriority(1)
                StatusDot(status: entry.status)
            }
            .contentShape(.rect).foregroundStyle(p.ink)
        }
        .buttonStyle(.plain)
        .listRowBackground(p.card)
        .listRowInsets(EdgeInsets(top: 9, leading: 12, bottom: 9, trailing: 14))
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if !entry.prn, entry.status != .taken { Button("Taken", systemImage: "checkmark") { router.act(record(store.state.book, entry, .taken)) }.tint(p.pipDeep) }
        }
        .swipeActions(edge: .trailing) {
            if entry.status == .taken || entry.status == .skipped { Button("Clear", systemImage: "trash", role: .destructive) { router.act(erase(store.state.book, entry)) } }
            if !entry.prn, entry.status != .skipped { Button("Skip", systemImage: "forward") { router.act(record(store.state.book, entry, .skipped)) }.tint(p.soft) }
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityHint("Changes this entry")
    }
}

struct EntrySheet: View {
    var entry: LogEntry
    @State private var late = false
    @State private var store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var p

    var body: some View {
        let med = store.meds.find(entry.medId)
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                if let med { PillChip(med, size: 56, tile: p.card) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(fmtDay(entry.day, "EEEE, d MMMM"))\(entry.prn ? "" : " · due \(fmtTime(entry.due))")").font(.display(14, .semibold)).foregroundStyle(p.pipInk).oneLine()
                    Text(entry.name).font(.display(25)).oneLine(0.6).accessibilityAddTraits(.isHeader)
                    Text("\(med.map { medicineDose($0, entry.amount) } ?? "") · \(entry.status == .taken ? "taken at \(fmtTime(entry.at ?? entry.due))" : entry.status.rawValue.lowercased())").font(.ui(15)).foregroundStyle(p.soft).oneLine()
                }
                Spacer(minLength: 0)
            }
            VStack(spacing: 0) {
                if !entry.prn, entry.status != .taken { row("Taken on time", "checkmark") { done(record(store.state.book, entry, .taken)) } }
                row(entry.status == .taken ? "Change the time" : "Taken at another time", "clock") { late = true }
                if !entry.prn, entry.status != .skipped { row("Skipped", "forward") { done(record(store.state.book, entry, .skipped)) } }
                if entry.status == .taken || entry.status == .skipped { row(entry.prn ? "Remove this entry" : "Clear this entry", "trash", p.danger) { done(erase(store.state.book, entry)) } }
            }
            .background(p.card, in: .rect(cornerRadius: 24))
        }
        .padding(20).padding(.top, 12)
        .fitted()
        .sheet(isPresented: $late) {
            TimePicker(title: "When did you take it?", day: entry.day, due: entry.prn ? nil : entry.due, time: dueTime(entry.at ?? entry.due)) { done(record(store.state.book, entry, .taken, at: "\(entry.day)T\($0)")) }
        }
    }

    private func done(_ o: Outcome) {
        Router.shared.act(o)
        dismiss()
    }

    private func row(_ title: String, _ icon: String, _ color: Color? = nil, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold)).frame(width: 24)
                Text(title).font(.ui(17, .medium)).oneLine()
                Spacer()
            }
            .foregroundStyle(color ?? p.ink).padding(.horizontal, 18).frame(minHeight: 54).contentShape(.rect)
        }
        .buttonStyle(Pressable())
    }
}

struct DayPage: View {
    @State var day: String
    @Binding var editing: LogEntry?
    @State private var router = Router.shared
    @State private var store = Store.shared
    @Environment(\.palette) private var p

    var body: some View {
        let today = dayKey(router.now)
        let list = entries(store.meds, store.routines, store.logs, Period(from: day, to: day), router.now)
        let groups = Dictionary(grouping: list.filter { !$0.prn }, by: \.due).sorted { $0.key < $1.key }
        let prn = list.filter(\.prn).sorted { $0.due < $1.due }
        List {
            if list.isEmpty {
                VStack(spacing: 8) { Pip(.idle, size: 80); Text("Nothing was scheduled.").foregroundStyle(p.soft) }
                    .frame(maxWidth: .infinity).padding(.vertical, 32).listRowBackground(Color.clear)
            }
            ForEach(groups, id: \.key) { due, es in
                let scene = es[0].routine?.scene ?? DayScene(minute: toMin(dueTime(due)))
                Section { ForEach(es) { EntryRow(entry: $0, editing: $editing) } } header: {
                    HStack(spacing: 8) {
                        SceneIcon(scene: scene, size: 20)
                        Text(scene.name).font(.display(16, .bold))
                        Spacer()
                        Text(fmtTime(due)).font(.ui(14))
                    }
                    .foregroundStyle(p.soft)
                }
            }
            if !prn.isEmpty { Section { ForEach(prn) { EntryRow(entry: $0, editing: $editing) } } header: { Text("When needed").font(.display(16, .bold)).foregroundStyle(p.soft) } }
            if list.contains(where: { $0.status == .missed }) {
                Text("Tap a dose to say what happened.").font(.ui(14)).foregroundStyle(p.soft).frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped).listSectionSpacing(14).scrollContentBackground(.hidden).background(p.milk).gutters()
        .navigationTitle(fmtDay(day, "EEE, d MMMM")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Previous day", systemImage: "chevron.left") { move(-1) }
                Button("Next day", systemImage: "chevron.right") { move(1) }.disabled(day >= today)
            }
        }
        .id(day)
    }

    private func move(_ n: Int) {
        Feels.tick()
        withAnimation(.smooth) { day = addDays(day, n) }
    }
}
