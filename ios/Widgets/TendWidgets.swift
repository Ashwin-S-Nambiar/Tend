import AppIntents
import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    var date: Date
    var model: TodayModel
    var week: [WeekDay]
    var logs: [DoseLog]
    var linked = true
}

struct TodayProvider: TimelineProvider {
    @MainActor private static func entry(_ at: Date) -> TodayEntry {
        let s = Store.shared
        return TodayEntry(date: at, model: s.today(at: at), week: calendarWeek(s.meds.active, s.routines, s.logs, at), logs: s.logs, linked: s.shared)
    }

    func placeholder(in context: Context) -> TodayEntry { MainActor.assumeIsolated { Self.entry(.now) } }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        Task { @MainActor in
            Store.shared.reload()
            completion(Self.entry(.now))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        Task { @MainActor in
            let s = Store.shared
            s.reload()
            let now = Date.now
            let moments = (0...1).flatMap { groupsOn(s.meds, s.routines, addDays(dayKey(now), $0)) }.flatMap { g in
                let due = dueDate(snoozedUntil(g, s.logs, nowKey(now)) ?? g.key)
                return [due, due.addingTimeInterval(2700), due.addingTimeInterval(7200)]
            }
            let midnight = dueDate("\(addDays(dayKey(now), 1))T00:00")
            let times = Set(moments + [midnight]).filter { $0 > now }.sorted().prefix(24)
            completion(Timeline(entries: ([now] + times).map(Self.entry), policy: .after(times.last ?? midnight)))
        }
    }
}

private func names(_ m: TodayModel, _ g: DoseGroup) -> String {
    joinNames(g.doses.compactMap { d in m.meds.find(d.medId)?.name })
}

private struct NextView: View {
    var e: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let m = e.model
        let focus = m.focus
        let scene = focus?.scene ?? m.next?.scene ?? .evening
        let p = scene == .night ? Palette.dark : .light
        let small = family == .systemSmall
        let open = focus?.doses.filter { doseState(e.logs, $0, nowKey(e.date)).pending } ?? []
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(meta).font(.display(small ? 12 : 14, .semibold)).opacity(0.8).oneLine()
                    Text(title).font(.display(small ? 17 : 22)).lineLimit(2).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                if !small { StillPip(size: 68, asleep: m.night) }
            }
            Spacer(minLength: 0)
            if let focus, focus.isDue, !open.isEmpty {
                HStack(spacing: 8) {
                    Button(intent: TakeDoseIntent(key: focus.key)) {
                        Text(small ? "Take" : takeLabel(open.count)).foregroundStyle(p.onPip).frame(maxWidth: .infinity, minHeight: 38).background(p.pipDeep, in: .capsule)
                    }
                    if !small {
                        Button(intent: SnoozeDoseIntent(key: focus.key)) {
                            Text("Snooze").foregroundStyle(p.ink).frame(maxWidth: .infinity, minHeight: 38).background(p.card, in: .capsule)
                        }
                    }
                }
                .font(.display(15, .bold)).oneLine().buttonStyle(.plain)
            } else if small { HStack { Spacer(); StillPip(size: 62, asleep: m.night) } }
        }
        .foregroundStyle(p.ink)
        .environment(\.palette, p)
        .widgetURL(URL(string: focus.map { "tend://dose/\($0.key)" } ?? "tend://today"))
        .containerBackground(for: .widget) { Canvas { drawScene(&$0, $1, scene, p) } }
    }

    private var meta: String {
        guard e.linked, !e.model.meds.isEmpty else { return "Tend" }
        guard let f = e.model.focus else { return "All done for now" }
        if f.state == .snoozed, let u = f.until { return "\(f.label) · \(fmtTime(u))" }
        return "\(f.label) · \(f.state == .due ? "due" : "at") \(fmtTime(f.key))"
    }

    private var title: String {
        let m = e.model
        if !e.linked { return "Open Tend to see your doses" }
        if m.meds.isEmpty { return "Add a medicine" }
        if let f = m.focus { return names(m, f.group) }
        return m.next.map { "Next: \(names(m, $0)) at \(fmtTime($0.key))\(relDayAfterTime($0.day, m.today))" } ?? "Nothing else scheduled"
    }
}

private struct LockView: View {
    var e: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let g = e.model.focus?.group ?? e.model.next
        Group {
            switch family {
            case .accessoryInline: Text(g.map { "\($0.label), \(fmtTime($0.key))" } ?? "All done")
            case .accessoryCircular:
                Gauge(value: Double(e.model.progress.done), in: 0...Double(max(1, e.model.progress.total))) { Image(systemName: "pills.fill") } currentValueLabel: {
                    Text("\(e.model.progress.done)/\(e.model.progress.total)")
                }
                .gaugeStyle(.accessoryCircularCapacity)
            default:
                VStack(alignment: .leading, spacing: 0) {
                    Label(g.map { "\(fmtTime($0.key))\(relDayAfterTime($0.day, e.model.today))" } ?? "All done", systemImage: "pills.fill").font(.headline).widgetAccentable()
                    Text(g?.label ?? "Nothing else scheduled")
                    Text(g.map { names(e.model, $0) } ?? "").foregroundStyle(.secondary).privacySensitive()
                }
                .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .widgetURL(URL(string: g.map { "tend://dose/\($0.key)" } ?? "tend://today"))
        .containerBackground(.clear, for: .widget)
    }
}

private struct WeekView: View {
    var e: TodayEntry
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = scheme == .dark ? Palette.dark : .light
        let total = e.week.map(\.total).reduce(0, +), done = e.week.map(\.done).reduce(0, +)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("This week").font(.display(17, .bold))
                Spacer()
                Text(total == 0 ? "Nothing scheduled" : "\(Int((Double(done) * 100 / Double(total)).rounded()))% logged").font(.ui(14)).foregroundStyle(p.soft)
            }
            .oneLine()
            HStack(spacing: 8) {
                ForEach(e.week) { d in
                    VStack(spacing: 6) {
                        Ring(day: d)
                        Text(fmtDay(d.day, "EEEEE")).font(.ui(12, d.today ? .bold : .medium)).foregroundStyle(d.today ? p.ink : p.soft)
                    }
                }
            }
            .accessibilityElement().accessibilityLabel("\(done) of \(total) doses logged this week")
        }
        .foregroundStyle(p.ink).environment(\.palette, p)
        .widgetURL(URL(string: "tend://history"))
        .containerBackground(p.card, for: .widget)
    }
}

struct NextDoseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "next", provider: TodayProvider()) { NextView(e: $0) }
            .configurationDisplayName("Next dose").description("The next dose, with Take and Snooze.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct LockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "lock", provider: TodayProvider()) { LockView(e: $0) }
            .configurationDisplayName("Next up").description("When the next dose is due.")
            .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "week", provider: TodayProvider()) { WeekView(e: $0) }
            .configurationDisplayName("This week").description("Seven days of logged doses.")
            .supportedFamilies([.systemMedium])
    }
}

@main
struct TendWidgets: WidgetBundle {
    var body: some Widget {
        NextDoseWidget()
        WeekWidget()
        LockWidget()
    }
}
