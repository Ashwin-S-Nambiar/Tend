import Foundation

func routineTime(_ routines: [Routine], _ id: RoutineId, _ day: String) -> String {
    guard let r = routines.first(where: { $0.id == id }) ?? Routine.defaults.first(where: { $0.id == id }) else { return "08:00" }
    return isWeekend(day) ? r.weekend ?? r.weekday : r.weekday
}

func anchorMin(_ anchor: Anchor, _ routines: [Routine], _ day: String) -> Int {
    switch anchor {
    case .time(let t, _): toMin(t)
    case .routine(let r, let offset, _): toMin(routineTime(routines, r, day)) + offset
    }
}

func courseEnd(_ c: Course) -> String? { c.end ?? c.days.map { addDays(c.start, $0 - 1) } }

struct CourseDay: Hashable {
    var n: Int
    var total: Int?
    var end: String?
}

func courseDay(_ med: Medicine, _ day: String) -> CourseDay? {
    guard let c = med.course else { return nil }
    let end = courseEnd(c)
    return CourseDay(n: dayDiff(c.start, day) + 1, total: end.map { dayDiff(c.start, $0) + 1 }, end: end)
}

func activeOn(_ med: Medicine, _ day: String) -> Bool {
    if med.isArchived || day < med.created.prefix(10) { return false }
    if let c = med.course {
        if day < c.start { return false }
        if let end = courseEnd(c), day > end { return false }
    }
    return true
}

func scheduledOn(_ s: Schedule, _ day: String) -> Bool {
    switch s {
    case .daily: return true
    case .weekdays(let days, _): return days.contains(weekday(day))
    case .interval(let n, let start, _):
        let d = dayDiff(start, day)
        return d >= 0 && d % max(1, n) == 0
    case .cycle(let on, let off, let start, _):
        let d = dayDiff(start, day)
        return d >= 0 && d % max(1, on + off) < on
    case .once(let when): return dueDay(when) == day
    case .prn: return false
    }
}

struct Dose: Hashable {
    var medId: String
    var due: String
    var routine: RoutineId?
    var amount: Double?
}

func dosesOn(_ meds: [Medicine], _ routines: [Routine], _ day: String) -> [Dose] {
    var out: [Dose] = []
    for med in meds where !med.isArchived && !med.schedule.isPrn {
        if case .once(let when) = med.schedule {
            if activeOn(med, day), scheduledOn(med.schedule, day) { out.append(Dose(medId: med.id, due: when, amount: med.amount)) }
            continue
        }
        var seen = Set<String>()
        let since = nowKey(dueDate(med.created).addingTimeInterval(-7200))
        for shift in -1...1 {
            let source = addDays(day, shift)
            guard activeOn(med, source), scheduledOn(med.schedule, source) else { continue }
            for anchor in med.schedule.anchors ?? [] {
                let m = anchorMin(anchor, routines, source)
                let carry = Int((Double(m) / 1440).rounded(.down))
                guard addDays(source, carry) == day else { continue }
                let due = dueKey(day, fromMin(m - carry * 1440))
                if due < since || !seen.insert(due).inserted { continue }
                out.append(Dose(medId: med.id, due: due, routine: anchor.routine, amount: anchor.amount ?? med.amount))
            }
        }
    }
    return out.enumerated().sorted { ($0.element.due, $0.offset) < ($1.element.due, $1.offset) }.map(\.element)
}

struct DoseGroup: Hashable, Identifiable {
    var key: String
    var day: String
    var routine: RoutineId?
    var scene: DayScene
    var label: String
    var doses: [Dose]
    var id: String { key }
}

func groupsOn(_ meds: [Medicine], _ routines: [Routine], _ day: String) -> [DoseGroup] {
    var groups: [DoseGroup] = []
    for dose in dosesOn(meds, routines, day) {
        if let i = groups.firstIndex(where: { $0.key == dose.due }) {
            groups[i].doses.append(dose)
            continue
        }
        let scene = dose.routine?.scene ?? DayScene(minute: toMin(dueTime(dose.due)))
        groups.append(DoseGroup(key: dose.due, day: day, routine: dose.routine, scene: scene, label: scene.name, doses: [dose]))
    }
    let counts = Dictionary(grouping: groups, by: \.label).mapValues(\.count)
    return groups.map { g in
        var g = g
        if counts[g.label, default: 0] > 1, let r = g.routine { g.label = r.name }
        return g
    }
}

enum DoseState {
    case taken, skipped, snoozed, open
    var logged: Bool { self == .taken || self == .skipped }
    var pending: Bool { !logged }
}

func latestLog(_ logs: [DoseLog], _ medId: String, _ due: String) -> DoseLog? {
    logs.last { $0.due == due && $0.medId == medId }
}

func doseState(_ logs: [DoseLog], _ dose: Dose, _ now: String) -> DoseState {
    guard let l = latestLog(logs, dose.medId, dose.due) else { return .open }
    switch l.status {
    case .snoozed: return (l.snoozeUntil ?? "") > now ? .snoozed : .open
    case .taken: return .taken
    case .skipped: return .skipped
    }
}

enum GroupState {
    case upcoming, due, done, unlogged, snoozed
    var settled: Bool { self == .done || self == .upcoming }
}

func windowEnd(_ group: DoseGroup, _ next: DoseGroup?) -> Date {
    let start = dueDate(group.key)
    let limit = min(start.addingTimeInterval(7200), next.map { dueDate($0.key) } ?? .distantFuture)
    return max(start.addingTimeInterval(2700), limit)
}

func groupState(_ group: DoseGroup, _ logs: [DoseLog], _ now: Date, next: DoseGroup? = nil) -> GroupState {
    let nk = nowKey(now)
    let states = group.doses.map { doseState(logs, $0, nk) }
    if states.allSatisfy(\.logged) { return .done }
    if nk < group.key { return .upcoming }
    if states.contains(.snoozed), !states.contains(.open) { return .snoozed }
    return now >= windowEnd(group, next) ? .unlogged : .due
}

func snoozedUntil(_ group: DoseGroup, _ logs: [DoseLog], _ now: String) -> String? {
    group.doses.compactMap { d in
        guard let l = latestLog(logs, d.medId, d.due), l.status == .snoozed, let until = l.snoozeUntil, until > now else { return nil }
        return until
    }.max()
}

struct PrnState: Hashable {
    var todayCount: Int
    var last: String?
    var nextAt: String?
    var full: Bool
    var canTake: Bool { nextAt == nil && !full }
}

func prnState(_ med: Medicine, _ logs: [DoseLog], _ now: Date) -> PrnState? {
    guard case .prn(let gap, let most) = med.schedule else { return nil }
    let nk = nowKey(now)
    let taken = logs.filter { $0.medId == med.id && $0.status == .taken }.map { $0.at ?? $0.due }.sorted()
    let count = taken.filter { $0.hasPrefix(dueDay(nk)) }.count
    var next: String?
    if let last = taken.last, let gap, gap > 0 {
        let at = nowKey(dueDate(last).addingTimeInterval(gap * 3600))
        if at > nk { next = at }
    }
    return PrnState(todayCount: count, last: taken.last, nextAt: next, full: most.map { count >= $0 } ?? false)
}

func perDay(_ med: Medicine, _ routines: [Routine], _ from: String) -> Double {
    if med.schedule.isPrn { return 0 }
    var n = 0.0
    for i in 0..<28 {
        let day = addDays(from, i)
        guard scheduledOn(med.schedule, day) else { continue }
        guard let anchors = med.schedule.anchors else { n += med.amount; continue }
        var seen = Set<Int>()
        for a in anchors where seen.insert(anchorMin(a, routines, day)).inserted { n += a.amount ?? med.amount }
    }
    return n / 28
}

struct StockInfo: Hashable {
    var count: Double
    var days: Int?
    var low: Bool
}

func stockInfo(_ med: Medicine, _ routines: [Routine], _ from: String) -> StockInfo? {
    guard let stock = med.stock else { return nil }
    let rate = perDay(med, routines, from)
    let days = rate > 0 ? Int((stock.count / rate).rounded(.down)) : nil
    return StockInfo(count: stock.count, days: days, low: days.map { $0 <= stock.refillAtDays } ?? false)
}

func nextGroup(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ now: Date) -> DoseGroup? {
    let nk = nowKey(now)
    for i in 0..<8 {
        for g in groupsOn(meds, routines, addDays(dueDay(nk), i)) where g.key > nk {
            if g.doses.contains(where: { doseState(logs, $0, nk).pending }) { return g }
        }
    }
    return nil
}

struct Slot: Hashable, Identifiable {
    var group: DoseGroup
    var state: GroupState
    var until: String?
    var id: String { group.key }
    var key: String { group.key }
    var day: String { group.day }
    var label: String { group.label }
    var scene: DayScene { group.scene }
    var doses: [Dose] { group.doses }
    var isDue: Bool { state == .due || state == .snoozed }
}

func slotsOn(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ day: String, _ now: Date) -> [Slot] {
    let groups = groupsOn(meds, routines, day)
    let nk = nowKey(now)
    return groups.enumerated().map { i, g in
        Slot(group: g, state: groupState(g, logs, now, next: i + 1 < groups.count ? groups[i + 1] : nil), until: snoozedUntil(g, logs, nk))
    }
}

struct Progress: Hashable {
    var total = 0
    var done = 0
}

func countLogged(_ slots: [Slot], _ logs: [DoseLog], _ now: Date) -> Progress {
    let nk = nowKey(now)
    var p = Progress()
    for d in slots.flatMap(\.doses) {
        p.total += 1
        if doseState(logs, d, nk).logged { p.done += 1 }
    }
    return p
}

struct PrnRow: Identifiable { var med: Medicine; var state: PrnState?; var id: String { med.id } }
struct StockRow: Identifiable { var med: Medicine; var info: StockInfo; var id: String { med.id } }
struct CourseRow: Identifiable { var med: Medicine; var day: CourseDay; var id: String { med.id } }

struct TodayModel {
    var now: Date
    var today: String
    var meds: [Medicine]
    var slots: [Slot]
    var focus: Slot?
    var later: [Slot]
    var past: [Slot]
    var missed: [Slot]
    var prn: [PrnRow]
    var stock: [StockRow]
    var courses: [CourseRow]
    var progress: Progress
    var night: Bool
    var allDone: Bool
    var next: DoseGroup?
    var low: [StockRow] { stock.filter(\.info.low) }

    init(meds all: [Medicine], routines: [Routine], logs: [DoseLog], now: Date) {
        self.now = now
        let day = dayKey(now)
        today = day
        let active = all.active
        meds = active
        let slots = slotsOn(active, routines, logs, day, now)
        self.slots = slots
        let focus = slots.first { $0.state == .due } ?? slots.first { $0.state == .snoozed } ?? slots.first { $0.state == .upcoming }
        self.focus = focus
        later = slots.filter { $0 != focus && ($0.state == .upcoming || $0.state == .snoozed) }
        past = slots.filter { $0 != focus && $0.state == .done }
        missed = slotsOn(active, routines, logs, addDays(day, -1), now).filter { $0.state != .done } + slots.filter { $0 != focus && $0.state == .unlogged }
        prn = active.filter(\.schedule.isPrn).map { PrnRow(med: $0, state: prnState($0, logs, now)) }
        stock = active.compactMap { m in stockInfo(m, routines, day).map { StockRow(med: m, info: $0) } }
        courses = active.compactMap { m in courseDay(m, day).flatMap { $0.total == nil ? nil : CourseRow(med: m, day: $0) } }
        progress = countLogged(slots, logs, now)
        let done = !slots.isEmpty && slots.allSatisfy { $0.state == .done || $0.state == .unlogged }
        allDone = done
        let bed = slots.last { $0.scene == .night }
        night = done && (bed.map { $0.state == .done } ?? (dueTime(nowKey(now)) >= "21:00"))
        next = nextGroup(active, routines, logs, now)
    }
}

func findSlot(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ due: String, _ now: Date) -> Slot? {
    let active = meds.active
    if due == "next" {
        let todays = slotsOn(active, routines, logs, dayKey(now), now)
        if let s = todays.first(where: { $0.state == .due }) ?? todays.first(where: { $0.state == .snoozed }) { return s }
        guard let g = nextGroup(active, routines, logs, now) else { return nil }
        return slotsOn(active, routines, logs, g.day, now).first { $0.key == g.key }
    }
    let slots = slotsOn(active, routines, logs, dueDay(due), now)
    return slots.first { $0.key == due } ?? slots.first { $0.doses.contains { $0.due == due } }
}

struct WeekDay: Hashable, Identifiable {
    var day: String
    var future: Bool
    var today: Bool
    var total: Int
    var done: Int
    var id: String { day }
    var fill: Double { total == 0 ? 0 : Double(done) / Double(total) }
}

func calendarWeek(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ now: Date) -> [WeekDay] {
    let today = dayKey(now)
    let monday = addDays(today, -((weekday(today) + 6) % 7))
    return weekFrom(monday, meds, routines, logs, now)
}

func lastDays(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ now: Date) -> [WeekDay] {
    weekFrom(addDays(dayKey(now), -6), meds, routines, logs, now)
}

private func weekFrom(_ start: String, _ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ now: Date) -> [WeekDay] {
    let today = dayKey(now)
    return (0..<7).map { i in
        let day = addDays(start, i)
        let future = day > today
        let slots = future ? [] : slotsOn(meds, routines, logs, day, day == today ? now : dueDate("\(day)T23:59"))
        let p = countLogged(slots, logs, now)
        return WeekDay(day: day, future: future, today: day == today, total: p.total, done: p.done)
    }
}

func joinNames(_ xs: [String]) -> String {
    xs.count < 2 ? xs.joined() : xs.dropLast().joined(separator: ", ") + " and " + xs.last!
}

func tidyName(_ raw: String) -> String {
    String(raw.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(24)).trimmingCharacters(in: .whitespaces)
}

func greeting(_ hour: Int, name: String) -> String { name.isEmpty ? greeting(hour) : "\(greeting(hour)), \(name)" }

func greeting(_ hour: Int) -> String {
    switch hour {
    case ..<5: "Good night"
    case ..<12: "Good morning"
    case ..<17: "Good afternoon"
    default: "Good evening"
    }
}

func takeLabel(_ n: Int) -> String { n == 1 ? "Take" : n == 2 ? "Take both" : "Take all \(n)" }
