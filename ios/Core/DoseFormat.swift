import Foundation

func fmtNum(_ n: Double) -> String {
    n.formatted(.number.precision(.fractionLength(0...3)).locale(Locale(identifier: "en_US")))
}

func plainNum(_ n: Double) -> String { fmtNum(n).replacingOccurrences(of: ",", with: "") }

func fmtAmount(_ n: Double) -> String {
    let whole = n.rounded(.down)
    let marks = [25: "¼", 50: "½", 75: "¾"]
    if let mark = marks[Int(((n - whole) * 100).rounded())] { return whole == 0 ? mark : "\(Int(whole))\(mark)" }
    return fmtNum(n)
}

func fmtStrength(_ s: Strength) -> String { "\(fmtNum(s.value)) \(s.unit.rawValue)" }

extension MedForm {
    var nouns: (one: String, many: String) {
        switch self {
        case .tablet: ("tablet", "tablets")
        case .capsule: ("capsule", "capsules")
        case .liquid: ("ml", "ml")
        case .drops: ("drop", "drops")
        case .puff: ("puff", "puffs")
        case .injection: ("injection", "injections")
        case .patch: ("patch", "patches")
        case .cream: ("application", "applications")
        }
    }
}

func medicineDose(_ med: Medicine, _ amount: Double? = nil) -> String {
    let n = amount ?? med.amount
    if med.form == .cream, let i = med.instructions { return i }
    if let u = med.doseUnit { return "\(fmtAmount(n)) \(u.rawValue)" }
    let (one, many) = med.form.nouns
    return "\(fmtAmount(n)) \(n > 0 && n <= 1 ? one : many)"
}

func doseText(_ med: Medicine, _ amount: Double? = nil) -> String {
    let at = med.schedule.anchors ?? []
    let varies = at.contains { $0.amount != nil && $0.amount != med.amount }
    if amount == nil, varies, !(med.form == .cream && med.instructions != nil) {
        return "\(at.map { fmtAmount($0.amount ?? med.amount) }.joined(separator: " / ")) \(med.doseUnit?.rawValue ?? med.form.nouns.many)"
    }
    return medicineDose(med, amount)
}

func strengthText(_ med: Medicine) -> String? { med.strengthLabel ?? med.strength.map(fmtStrength) }

func doseLine(_ med: Medicine, food: Bool = true, amount: Double? = nil) -> String {
    [strengthText(med), doseText(med, amount), med.site, food ? med.food?.text : nil].compactMap { $0 }.joined(separator: " · ")
}

func doseNote(_ med: Medicine, food: Bool = true, extra: String? = nil) -> String {
    [strengthText(med), med.site, food ? med.food?.text : nil, extra].compactMap { $0 }.joined(separator: " · ")
}

func keepTogether(_ text: String) -> String {
    text.components(separatedBy: " · ").map { $0.count <= 24 ? $0.replacingOccurrences(of: " ", with: "\u{a0}") : $0 }.joined(separator: "\u{a0}· ")
}

func minutesLate(_ due: String, _ now: Date) -> Int { Int((now.timeIntervalSince(dueDate(due)) / 60).rounded(.down)) }

func fmtGap(_ due: String, _ now: Date) -> String? {
    let m = minutesLate(due, now)
    if abs(m) < 5 || abs(m) >= 720 { return nil }
    return m > 0 ? "\(fmtOffset(m)) ago" : "in \(fmtOffset(m))"
}

func fmtDrift(_ due: String, _ at: String) -> String? {
    let m = minutesLate(due, dueDate(at))
    return abs(m) < 15 ? nil : "\(fmtOffset(m)) \(m > 0 ? "after" : "before")"
}

func fmtOffset(_ min: Int) -> String {
    let m = abs(min)
    if m < 60 { return "\(m) min" }
    return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
}

func anchorText(_ a: Anchor) -> String {
    switch a {
    case .time(let t, _): return "at \(fmtTime(t))"
    case .routine(let r, let offset, _):
        if offset == 0 { return r == .wake ? "on waking" : "at \(r.name.lowercased())" }
        return "\(fmtOffset(offset)) \(offset < 0 ? "before" : "after") \(r == .wake ? "waking up" : r.name.lowercased())"
    }
}

private func sortKey(_ a: Anchor) -> Int {
    switch a {
    case .time(let t, _): toMin(t)
    case .routine(let r, let o, _): toMin(Routine.defaults.first { $0.id == r }!.weekday) + o
    }
}

private func anchorsText(_ at: [Anchor]) -> String {
    var runs: [[Anchor]] = []
    for a in at.sorted(by: { sortKey($0) < sortKey($1) }) {
        if let last = runs.last?.last, let r = a.routine, let lr = last.routine, r != .wake, lr != .wake, a.offset == last.offset {
            runs[runs.count - 1].append(a)
        } else { runs.append([a]) }
    }
    let parts = runs.map { run in joinNames([anchorText(run[0])] + run.dropFirst().compactMap { $0.routine?.name.lowercased() }) }
    if runs.contains(where: { $0.count > 1 }), parts.count > 1 { return parts.dropLast().joined(separator: ", ") + ", and " + parts.last! }
    return joinNames(parts)
}

private let dayNames = ["Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays"]

func scheduleParts(_ s: Schedule) -> (days: String, times: String?) {
    let days: String
    switch s {
    case .daily: days = "Every day"
    case .weekdays(let d, _):
        let sorted = d.sorted { ($0 + 6) % 7 < ($1 + 6) % 7 }
        days = sorted.count == 5 && !sorted.contains(0) && !sorted.contains(6) ? "Weekdays" : joinNames(sorted.map { dayNames[$0] })
    case .interval(let n, _, _): days = "Every \(n == 2 ? "other day" : "\(n) days")"
    case .cycle(let on, let off, _, _): days = "\(on) days on, \(off) off"
    case .once(let when): return ("Once, \(fmtDay(dueDay(when), "d MMM")) at \(fmtTime(when))", nil)
    case .prn(let gap, let most):
        let limits = [gap.flatMap { $0 > 0 ? "\(fmtNum($0)) h apart" : nil }, most.flatMap { $0 > 0 ? "up to \($0) a day" : nil }].compactMap { $0 }
        return ((["When needed"] + limits).joined(separator: ", "), nil)
    }
    return (days, anchorsText(s.anchors ?? []))
}

func scheduleText(_ s: Schedule) -> String {
    let p = scheduleParts(s)
    return p.times.map { "\(p.days), \($0)" } ?? p.days
}

func shortSchedule(_ s: Schedule) -> String {
    switch s {
    case .daily(let at): at.count == 1 ? "Once a day" : at.count == 2 ? "Twice a day" : "\(at.count) times a day"
    case .weekdays(let d, _): d.count == 1 ? dayNames[d[0]] : "\(d.count) days a week"
    case .interval(let n, _, _): n == 2 ? "Every other day" : "Every \(n) days"
    case .cycle(let on, let off, _, _): "\(on) on, \(off) off"
    case .once: "Once"
    case .prn: "When needed"
    }
}

func midLine(_ s: Schedule) -> String {
    if case .weekdays = s { return shortSchedule(s) }
    return shortSchedule(s).lowercased()
}

func plural(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? one : many ?? "\(one)s")" }
