import Foundation

enum EntryStatus: String, CaseIterable {
    case taken = "Taken", skipped = "Skipped", missed = "Not logged", ahead = "Not yet"
}

struct LogEntry: Hashable, Identifiable {
    var medId: String
    var name: String
    var due: String
    var routine: RoutineId?
    var amount: Double
    var at: String?
    var status: EntryStatus
    var prn: Bool
    var id: String { "\(medId)|\(due)" }
    var day: String { dueDay(due) }
}

struct Period: Hashable {
    var from: String
    var to: String
    var days: Int { dayDiff(from, to) + 1 }

    static func last(_ n: Int, back: Int = 0, today: String = dayKey()) -> Period {
        let to = addDays(today, -n * back)
        return Period(from: addDays(to, -(n - 1)), to: to)
    }

    static func month(back: Int = 0, today: String = dayKey()) -> Period {
        let c = Civil(today)
        let m = c.y * 12 + c.m - 1 - back
        let next = Civil(y: (m + 1) / 12, m: (m + 1) % 12 + 1, d: 1)
        return Period(from: Civil(y: m / 12, m: m % 12 + 1, d: 1).key, to: addDays(next.key, -1))
    }
}

func entries(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ period: Period, _ now: Date) -> [LogEntry] {
    struct Key: Hashable { var med: String; var due: String }
    let nk = nowKey(now)
    var last: [Key: DoseLog] = [:]
    for l in logs where dueDay(l.due) >= period.from && dueDay(l.due) <= period.to { last[Key(med: l.medId, due: l.due)] = l }
    var out: [LogEntry] = []
    for i in 0..<max(0, period.days) {
        let day = addDays(period.from, i)
        for d in dosesOn(meds, routines, day) {
            guard let med = meds.find(d.medId) else { continue }
            let log = last.removeValue(forKey: Key(med: d.medId, due: d.due))
            let status: EntryStatus = switch log?.status {
            case .taken: .taken
            case .skipped: .skipped
            default: d.due > nk || day == dueDay(nk) && minutesLate(d.due, now) < 120 ? .ahead : .missed
            }
            out.append(LogEntry(medId: d.medId, name: med.name, due: d.due, routine: d.routine, amount: log?.amount ?? d.amount ?? med.amount, at: log?.at, status: status, prn: false))
        }
    }
    for l in last.values where l.status != .snoozed {
        guard let med = meds.find(l.medId) else { continue }
        out.append(LogEntry(medId: l.medId, name: med.name, due: l.due, amount: l.amount ?? med.amount, at: l.at, status: l.status == .taken ? .taken : .skipped, prn: med.schedule.isPrn))
    }
    return out.sorted { $0.due == $1.due ? $0.name < $1.name : $0.due > $1.due }
}

struct Tally: Hashable {
    var taken = 0
    var skipped = 0
    var missed = 0
    var total: Int { taken + skipped + missed }
    var percent: Int? { total == 0 ? nil : Int((Double(taken) * 100 / Double(total)).rounded()) }

    init(_ list: [LogEntry]) {
        for e in list where !e.prn {
            switch e.status {
            case .taken: taken += 1
            case .skipped: skipped += 1
            case .missed: missed += 1
            case .ahead: break
            }
        }
    }

    subscript(status: EntryStatus) -> Int {
        switch status {
        case .taken: taken
        case .skipped: skipped
        case .missed: missed
        case .ahead: 0
        }
    }
}

func record(_ book: Book, _ entry: LogEntry, _ status: DoseStatus, at: String? = nil) -> Outcome {
    let prev = latestLog(book.logs, entry.medId, entry.due)
    let was = prev?.status == .taken ? prev?.amount ?? entry.amount : 0
    let taking = status == .taken
    let stamp = at ?? String(entry.due.prefix(16))
    let (a, u1) = putLogs(book, [DoseLog(medId: entry.medId, due: entry.due, status: status, amount: taking ? entry.amount : nil, at: stamp)])
    let (b, u2) = adjustStock(a, [(entry.medId, was - (taking ? entry.amount : 0))])
    return Outcome(book: b, undo: { u1(u2($0)) }, message: taking ? "\(entry.name) taken at \(fmtTime(stamp))" : "\(entry.name) skipped", feel: taking ? .taken : .skip)
}

func erase(_ book: Book, _ entry: LogEntry) -> Outcome {
    let prev = book.logs.filter { $0.medId == entry.medId && $0.due == entry.due }
    let was = prev.last.flatMap { $0.status == .taken ? $0.amount ?? entry.amount : nil } ?? 0
    let kept = Book(meds: book.meds, logs: book.logs.filter { !prev.contains($0) })
    let (b, u) = adjustStock(kept, [(entry.medId, was)])
    return Outcome(book: b, undo: { x in var y = u(x); y.logs += prev; return y }, message: "\(entry.name) cleared", feel: .quiet)
}

private func cell(_ s: String) -> String {
    let safe = "=+-@".contains(s.first ?? " ") ? "'\(s)" : s
    return safe.contains(where: { ",\"\n".contains($0) }) ? "\"\(safe.replacingOccurrences(of: "\"", with: "\"\""))\"" : safe
}

func historyCsv(_ meds: [Medicine], _ list: [LogEntry]) -> String {
    let rows = list.filter { $0.status != .ahead }.sorted { $0.due < $1.due }.map { e in
        [
            e.day,
            e.prn ? "" : dueTime(e.due),
            e.name,
            meds.find(e.medId).map { medicineDose($0, e.amount) } ?? "",
            e.status.rawValue,
            e.status == .taken ? String((e.at ?? "").replacingOccurrences(of: "T", with: " ").prefix(16)) : "",
        ].map(cell).joined(separator: ",")
    }
    return (["Date,Due,Medicine,Dose,Status,Logged at"] + rows).joined(separator: "\n")
}

func historyText(_ list: [LogEntry], _ period: Period, _ today: String) -> String {
    let t = Tally(list)
    let head = "Medicine history, \(fmtDay(period.from, "d MMM yyyy")) to \(fmtDay(min(period.to, today), "d MMM yyyy"))"
    let body = Dictionary(grouping: list.filter { $0.status != .ahead }, by: \.name).sorted { $0.key < $1.key }.map { name, es in
        if es.allSatisfy(\.prn) { return "\(name): taken \(plural(es.count, "time")) when needed" }
        let c = Tally(es)
        return "\(name): \(c.taken) of \(c.total) taken, \(c.skipped) skipped, \(c.missed) not logged"
    }
    return ([head, "\(t.taken) taken, \(t.skipped) skipped, \(t.missed) not logged", ""] + body).joined(separator: "\n")
}
