import Foundation

struct Book: Hashable {
    var meds: [Medicine] = []
    var logs: [DoseLog] = []
}

typealias Edit = (Book) -> Book

enum Feel { case taken, skip, snooze, quiet }

struct Outcome {
    var book: Book
    var undo: Edit
    var message: String
    var feel: Feel
}

private func chain(_ undos: Edit...) -> Edit { { b in undos.reversed().reduce(b) { $1($0) } } }

private func matches(_ a: DoseLog, _ b: DoseLog) -> Bool { a.medId == b.medId && a.due == b.due }

func putLogs(_ book: Book, _ logs: [DoseLog]) -> (Book, Edit) {
    let prev = logs.compactMap { l in book.logs.first { matches($0, l) } }
    func without(_ xs: [DoseLog]) -> [DoseLog] { xs.filter { x in !logs.contains { matches($0, x) } } }
    var next = book
    next.logs = without(book.logs) + logs
    return (next, { b in Book(meds: b.meds, logs: without(b.logs) + prev) })
}

func putMed(_ book: Book, _ med: Medicine) -> (Book, Edit) {
    let prev = book.meds.find(med.id)
    func swap(_ meds: [Medicine], _ m: Medicine?) -> [Medicine] { (meds.filter { $0.id != med.id } + [m].compactMap { $0 }).byCreation }
    return (Book(meds: swap(book.meds, med), logs: book.logs), { b in Book(meds: swap(b.meds, prev), logs: b.logs) })
}

func deleteMed(_ book: Book, _ id: String) -> (Book, Edit) {
    let prev = book.meds.find(id)
    let logs = book.logs.filter { $0.medId == id }
    let next = Book(meds: book.meds.filter { $0.id != id }, logs: book.logs.filter { $0.medId != id })
    return (next, { b in
        Book(meds: (b.meds.filter { $0.id != id } + [prev].compactMap { $0 }).byCreation, logs: b.logs.filter { $0.medId != id } + logs)
    })
}

func adjustStock(_ book: Book, _ changes: [(id: String, by: Double)]) -> (Book, Edit) {
    var applied: [String: Double] = [:]
    var next = book
    for (i, m) in book.meds.enumerated() {
        guard let stock = m.stock else { continue }
        let by = changes.filter { $0.id == m.id }.reduce(0) { $0 + $1.by }
        if by == 0 { continue }
        let count = max(0, stock.count + by)
        applied[m.id] = count - stock.count
        next.meds[i].stock?.count = count
    }
    return (next, { b in
        var b = b
        for (i, m) in b.meds.enumerated() {
            if let back = applied[m.id], let stock = m.stock { b.meds[i].stock?.count = max(0, stock.count - back) }
        }
        return b
    })
}

private func subject(_ book: Book, _ doses: [Dose], _ label: String) -> String {
    doses.count == 1 ? book.meds.find(doses[0].medId)?.name ?? label : label
}

private func taken(_ what: String, _ at: String) -> String {
    at.prefix(16) == nowKey().prefix(16) ? "\(what) taken" : "\(what) taken at \(fmtTime(at))"
}

func take(_ book: Book, _ doses: [Dose], _ label: String, at: String = nowKey()) -> Outcome? {
    let fresh = doses.filter { latestLog(book.logs, $0.medId, $0.due)?.status != .taken }
    if fresh.isEmpty { return nil }
    func amount(_ d: Dose) -> Double { d.amount ?? book.meds.find(d.medId)?.amount ?? 1 }
    let (a, u1) = putLogs(book, fresh.map { DoseLog(medId: $0.medId, due: $0.due, status: .taken, amount: amount($0), at: at) })
    let (b, u2) = adjustStock(a, fresh.map { ($0.medId, -amount($0)) })
    return Outcome(book: b, undo: chain(u1, u2), message: taken(subject(book, fresh, label), at), feel: .taken)
}

func takeOnTime(_ book: Book, _ doses: [Dose], _ label: String) -> Outcome? {
    let fresh = doses.filter { latestLog(book.logs, $0.medId, $0.due)?.status != .taken }
    guard let first = fresh.first else { return nil }
    func amount(_ d: Dose) -> Double { d.amount ?? book.meds.find(d.medId)?.amount ?? 1 }
    let (a, u1) = putLogs(book, fresh.map { DoseLog(medId: $0.medId, due: $0.due, status: .taken, amount: amount($0), at: String($0.due.prefix(16))) })
    let (b, u2) = adjustStock(a, fresh.map { ($0.medId, -amount($0)) })
    let same = fresh.allSatisfy { $0.due == first.due }
    return Outcome(book: b, undo: chain(u1, u2), message: same ? taken(subject(book, fresh, label), first.due) : "\(plural(fresh.count, "dose")) logged on time", feel: .taken)
}

func skip(_ book: Book, _ doses: [Dose], _ label: String, at: String = nowKey()) -> Outcome? {
    if doses.isEmpty { return nil }
    let refunds: [(id: String, by: Double)] = doses.compactMap { d in
        guard let prev = latestLog(book.logs, d.medId, d.due), prev.status == .taken else { return nil }
        return (d.medId, prev.amount ?? d.amount ?? book.meds.find(d.medId)?.amount ?? 1)
    }
    let (a, u1) = putLogs(book, doses.map { DoseLog(medId: $0.medId, due: $0.due, status: .skipped, at: at) })
    let (b, u2) = adjustStock(a, refunds)
    return Outcome(book: b, undo: chain(u1, u2), message: "\(subject(book, doses, label)) skipped", feel: .skip)
}

func snooze(_ book: Book, _ group: DoseGroup, minutes: Int, now: Date = Clock.now()) -> Outcome? {
    let until = nowKey(max(now, dueDate(group.key)).addingTimeInterval(Double(minutes) * 60))
    let open = group.doses.filter { d in
        let s = latestLog(book.logs, d.medId, d.due)?.status
        return s != .taken && s != .skipped
    }
    if open.isEmpty { return nil }
    let (a, u) = putLogs(book, open.map { DoseLog(medId: $0.medId, due: $0.due, status: .snoozed, snoozeUntil: until) })
    return Outcome(book: a, undo: u, message: "\(subject(book, open, group.label)) moved to \(fmtTime(until))", feel: .snooze)
}

func unlog(_ book: Book, _ dose: Dose) -> Outcome? {
    guard let prev = latestLog(book.logs, dose.medId, dose.due) else { return nil }
    let med = book.meds.find(dose.medId)
    let (a, u1) = putLogs(book, [DoseLog(medId: dose.medId, due: dose.due, status: .snoozed, snoozeUntil: dose.due)])
    let back = prev.status == .taken ? prev.amount ?? dose.amount ?? med?.amount ?? 0 : 0
    let (b, u2) = adjustStock(a, [(dose.medId, back)])
    return Outcome(book: b, undo: chain(u1, u2), message: "\(med?.name ?? "Dose") cleared", feel: .quiet)
}

func takePrn(_ book: Book, _ med: Medicine, at: String = nowKey()) -> Outcome {
    let (a, u1) = putLogs(book, [DoseLog(medId: med.id, due: at, status: .taken, amount: med.amount, at: at)])
    let (b, u2) = adjustStock(a, [(med.id, -med.amount)])
    return Outcome(book: b, undo: chain(u1, u2), message: taken(med.name, at), feel: .taken)
}

func refill(_ book: Book, _ med: Medicine) -> Outcome {
    let by = med.stock?.pack ?? 10
    let (a, u) = adjustStock(book, [(med.id, by)])
    return Outcome(book: a, undo: u, message: "Added \(fmtNum(by)) \(med.name)", feel: .quiet)
}
