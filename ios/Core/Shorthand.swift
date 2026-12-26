import Foundation

struct Parsed: Hashable {
    var name = ""
    var strength: Strength?
    var form: MedForm?
    var amount: Double?
    var amounts: [RoutineId: Double]?
    var doseUnit: DoseUnit?
    var slots: [RoutineId]?
    var prn = false
    var stat = false
    var weekly = false
    var everyDays: Int?
    var food: Food?
    var days: Int?

    var understood: Bool { !name.isEmpty && (!(slots ?? []).isEmpty || prn || stat) }
}

private let forms: [String: MedForm] = [
    "TAB": .tablet, "TABLET": .tablet, "CAP": .capsule, "CAPSULE": .capsule,
    "SYP": .liquid, "SYRUP": .liquid, "SUSP": .liquid, "INJ": .injection,
    "DROPS": .drops, "DROP": .drops, "OINT": .cream, "CREAM": .cream, "GEL": .cream,
    "PUFF": .puff, "PUFFS": .puff, "INHALER": .puff, "PATCH": .patch,
]

private let frequencies: [String: [RoutineId]] = [
    "OD": [.breakfast], "QD": [.breakfast],
    "BD": [.breakfast, .dinner], "BID": [.breakfast, .dinner],
    "TDS": [.breakfast, .lunch, .dinner], "TID": [.breakfast, .lunch, .dinner],
    "QID": [.breakfast, .lunch, .dinner, .bed], "HS": [.bed],
]

private func amountOf(_ s: String) -> Double {
    if s == "½" { return 0.5 }
    return s.hasSuffix("½") ? (Double(s.dropLast()) ?? 0) + 0.5 : Double(s) ?? 0
}

private func unitOf(_ s: String) -> StrengthUnit {
    switch s.lowercased() {
    case "iu": .iu
    case "u", "unit", "units": .units
    case "µg", "mcg": .mcg
    case "g": .g
    case "ml": .ml
    default: .mg
    }
}

private func squash(_ s: String) -> String { s.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

func parse(_ line: String) -> Parsed {
    var rest = " \(squash(line)) "
    var out = Parsed()

    func grab(_ pattern: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        let ns = rest as NSString
        guard let m = re.firstMatch(in: rest, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let groups = (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : ns.substring(with: m.range(at: $0)) }
        rest = ns.replacingCharacters(in: m.range, with: " ")
        return groups
    }

    let pattern = grab("(?:^|\\s)([0-9½]+)\\s*-\\s*([0-9½]+)\\s*-\\s*([0-9½]+)(?:\\s*-\\s*([0-9½]+))?(?=\\s|$)")
    if let pattern {
        let parts = pattern.dropFirst().filter { !$0.isEmpty }
        let names: [RoutineId] = parts.count == 4 ? [.breakfast, .lunch, .dinner, .bed] : [.breakfast, .lunch, .dinner]
        var slots: [RoutineId] = []
        var amounts: [RoutineId: Double] = [:]
        for (slot, part) in zip(names, parts) where amountOf(part) > 0 {
            slots.append(slot)
            amounts[slot] = amountOf(part)
        }
        out.slots = slots
        out.amounts = amounts
        out.amount = slots.first.flatMap { amounts[$0] }
        if grab("\\bunits?\\b") != nil {
            out.doseUnit = .units
            out.form = .injection
        }
    }

    if let m = grab("\\b(?:x|for)\\s*(\\d+)\\s*(days?|d|weeks?|wks?|w|months?|m)\\b"), let n = Int(m[1]) {
        out.days = switch m[2].lowercased().first {
        case "w": n * 7
        case "m": n * 30
        default: n
        }
    }

    if let m = grab("(\\d*\\.?\\d+)\\s*(mg|mcg|µg|g|ml|iu|units?|u)\\b"), let v = Double(m[1]) {
        out.strength = Strength(value: v, unit: unitOf(m[2]))
    }

    if grab("\\b(?:AC|before (?:food|meals?))\\b\\.?") != nil { out.food = .before }
    else if grab("\\b(?:PC|after (?:food|meals?))\\b\\.?") != nil { out.food = .after }
    else if grab("\\bwith (?:food|meals?)\\b") != nil { out.food = .with }
    else if grab("\\b(?:on an empty stomach|empty stomach)\\b") != nil { out.food = .empty }

    if grab("\\b(?:weekly|once a week|every week)\\b") != nil { out.weekly = true }
    if grab("\\b(?:alternate days?|every other day|EOD)\\b") != nil { out.everyDays = 2 }

    var kept: [String] = []
    for word in rest.split(separator: " ").map(String.init) {
        let k = word.uppercased().hasSuffix(".") ? String(word.uppercased().dropLast()) : word.uppercased()
        if k == "SOS" || k == "PRN" { out.prn = true }
        else if k == "STAT" { out.stat = true }
        else if let slots = frequencies[k] {
            if out.slots == nil { out.slots = slots } else if k == "HS", out.slots?.contains(.bed) == false { out.slots?.append(.bed) }
        } else if let form = forms[k] {
            if out.form == nil { out.form = form }
        } else { kept.append(word) }
    }

    if out.form == .liquid, out.strength?.unit == .ml {
        out.amount = out.strength?.value
        out.strength = nil
    }
    if out.form == .injection, let s = out.strength, s.unit == .units {
        out.doseUnit = .units
        out.amount = s.value
        if let slots = out.slots { out.amounts = Dictionary(uniqueKeysWithValues: slots.map { ($0, s.value) }) }
        out.strength = nil
    }

    let name = kept.joined(separator: " ").components(separatedBy: CharacterSet(charactersIn: ",;")).joined(separator: " ")
    out.name = squash(name).split(separator: " ").map { w in w == w.lowercased() ? String(w).capitalizedFirst : String(w) }.joined(separator: " ")
    return out
}

func echo(_ p: Parsed) -> [String] {
    var out: [String] = []
    if !p.name.isEmpty { out.append(p.name) }
    if let s = p.strength { out.append(fmtStrength(s)) }
    if let slots = p.slots, !slots.isEmpty {
        let words: [RoutineId: String] = [.wake: "on waking", .breakfast: "morning", .lunch: "afternoon", .dinner: "night", .bed: "bedtime"]
        out.append(slots.map { slot in
            let n = p.amounts?[slot] ?? p.amount ?? 1
            let unit = p.doseUnit != nil ? " units" : p.form == .liquid ? " ml" : ""
            return "\(n == 0.5 ? "half" : fmtNum(n))\(unit) \(words[slot]!)"
        }.joined(separator: ", "))
    } else if p.prn { out.append("only when needed") } else if p.stat { out.append("once, right away") }
    if p.weekly { out.append("once a week") }
    if p.everyDays == 2 { out.append("every other day") }
    if let f = p.food { out.append(f.text) }
    if let d = p.days { out.append("for \(d) days") }
    return out
}

func shorthandFromScan(_ lines: [String]) -> String {
    let clean = lines.map(squash).filter { $0.count > 1 }
    if let hit = clean.first(where: { parse($0).understood }) { return hit }
    for i in clean.indices {
        let joined = clean[i..<min(clean.count, i + 3)].joined(separator: " ")
        if parse(joined).understood { return joined }
    }
    return String(clean.prefix(3).joined(separator: " ").prefix(80))
}
