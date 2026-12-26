import Foundation

enum MedicineType: String, CaseIterable, Identifiable {
    case tablet = "Tablet", capsule = "Capsule", liquid = "Liquid", insulin = "Insulin", injection = "Injection"
    case puff = "Inhaler", drops = "Drops", cream = "Cream / gel", patch = "Patch"
    var id: String { rawValue }

    var form: MedForm {
        switch self {
        case .tablet: .tablet
        case .capsule: .capsule
        case .liquid: .liquid
        case .insulin, .injection: .injection
        case .puff: .puff
        case .drops: .drops
        case .cream: .cream
        case .patch: .patch
        }
    }

    init(_ form: MedForm, insulin: Bool = false) {
        self = insulin ? .insulin : Self.allCases.first { $0.form == form && $0 != .insulin }!
    }
}

struct FormFields {
    var amount: String
    var noun: String
    var strength: String
    var stock: String?
    var site: String?
    var siteExample = ""
}

extension MedForm {
    var fields: FormFields {
        switch self {
        case .tablet: FormFields(amount: "Tablets per dose", noun: "tablets", strength: "500 mg", stock: "tablets")
        case .capsule: FormFields(amount: "Capsules per dose", noun: "capsules", strength: "20 mg", stock: "capsules")
        case .liquid: FormFields(amount: "Volume per dose", noun: "ml", strength: "250 mg / 5 ml", stock: "ml")
        case .puff: FormFields(amount: "Puffs per dose", noun: "puffs", strength: "100 mcg / puff", stock: "puffs")
        case .drops: FormFields(amount: "Drops per dose", noun: "drops", strength: "0.5%", site: "Where to use", siteExample: "Both eyes, or right ear")
        case .injection: FormFields(amount: "Amount per dose", noun: "injections", strength: "40 mg / 0.4 ml")
        case .cream: FormFields(amount: "Amount to apply", noun: "applications", strength: "1%", site: "Where to apply", siteExample: "Affected area, or left arm")
        case .patch: FormFields(amount: "Patches per change", noun: "patches", strength: "25 mcg / hour", stock: "patches", site: "How to apply", siteExample: "Rotate the site as prescribed")
        }
    }

    var hasFoodTiming: Bool { [.tablet, .capsule, .liquid].contains(self) }
    var wholeOnly: Bool { [.capsule, .drops, .puff, .patch].contains(self) }

    var look: Look {
        switch self {
        case .capsule: Look(shape: .cap, colors: ["#e9a23b", "#f6d57a"])
        case .tablet: Look(shape: .round, colors: ["#ffffff"])
        case .liquid: Look(shape: .oval, colors: ["#f08a6c"])
        default: Look(shape: .oval, colors: ["#8fc6e8"])
        }
    }
}

func isInsulin(_ med: Medicine) -> Bool {
    if let i = med.insulin { return i }
    let names = ["insulin", "apidra", "lantus", "humalog", "novorapid", "fiasp", "tresiba", "levemir", "toujeo", "novomix"]
    let words = med.name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    return med.form == .injection && med.doseUnit == .units && words.contains(where: names.contains)
}

struct ClockTime: Hashable, Identifiable {
    var id: Int
    var t: String
}

struct Draft: Hashable {
    var name = ""
    var strength = ""
    var unit: StrengthUnit = .mg
    var form: MedForm = .tablet
    var amount = 1.0
    var food: Food?
    var shape: PillShape = .round
    var colors = ["#ffffff"]
    var kind: Schedule.Kind = .daily
    var routines: [RoutineId] = [.breakfast]
    var times: [ClockTime] = []
    var before = false
    var beforeMin = 30
    var doseUnit: DoseUnit?
    var insulin = false
    var strengthLabel = ""
    var instructions = ""
    var site = ""
    var variable = false
    var amounts: [String: String] = [:]
    var offsets: [RoutineId: Int] = [:]
    var days: [Int]
    var everyDays = 2
    var on = 21
    var off = 7
    var once: String
    var gap = 0.0
    var limitGap = false
    var limitMax = false
    var max = 0
    var course = false
    var courseDays = 5
    var start: String
    var stock = false
    var count = 30.0
    var refill = 7
    var pack = 10.0
    var notes = ""

    init() {
        let today = dayKey()
        days = [weekday(today)]
        once = "\(today)T09:00"
        start = today
    }

    var type: MedicineType { MedicineType(form, insulin: insulin) }
    var scheduled: Bool { kind != .once && kind != .prn }

    init(_ m: Medicine) {
        self.init()
        let at = m.schedule.anchors ?? []
        name = m.name
        strength = m.strength.map { plainNum($0.value) } ?? ""
        unit = m.strength?.unit ?? .mg
        doseUnit = m.doseUnit
        insulin = isInsulin(m)
        strengthLabel = m.strengthLabel ?? ""
        instructions = m.instructions ?? ""
        site = m.site ?? ""
        variable = at.contains { $0.amount != nil }
        for (i, a) in at.enumerated() {
            amounts[a.routine?.rawValue ?? "time-\(i)"] = plainNum(a.amount ?? m.amount)
            if let r = a.routine { offsets[r] = a.offset } else if case .time(let t, _) = a { times.append(ClockTime(id: i, t: t)) }
        }
        beforeMin = abs(at.first { ($0.offset ?? 0) < 0 && $0.routine?.isMeal == true }?.offset ?? 30)
        form = m.form
        amount = m.amount
        food = m.food
        shape = m.look.shape
        colors = m.look.colors
        kind = m.schedule.kind
        routines = at.compactMap(\.routine)
        before = at.contains { ($0.offset ?? 0) < 0 }
        start = m.course?.start ?? start
        switch m.schedule {
        case .weekdays(let d, _): days = d
        case .interval(let n, let s, _): (everyDays, start) = (n, s)
        case .cycle(let a, let b, let s, _): (on, off, start) = (a, b, s)
        case .once(let when): once = when
        case .prn(let g, let most):
            gap = g ?? 0
            limitGap = g != nil
            max = most ?? 0
            limitMax = most != nil
        case .daily: break
        }
        course = m.course != nil
        courseDays = m.course?.days ?? courseDays
        if let s = m.stock { (stock, count, refill, pack) = (true, s.count, s.refillAtDays, s.pack) }
        notes = m.notes ?? ""
    }

    func offset(_ r: RoutineId) -> Int { offsets[r] ?? (before && r.isMeal ? -beforeMin : 0) }

    var anchors: [Anchor] {
        func dose(_ key: String) -> Double? { variable ? Double(amounts[key] ?? "") ?? .nan : nil }
        return RoutineId.allCases.filter(routines.contains).map { .routine($0, offsetMin: offset($0), amount: dose($0.rawValue)) }
            + times.map { .time($0.t, amount: dose("time-\($0.id)")) }
    }

    mutating func select(_ type: MedicineType) {
        if type == self.type { return }
        form = type.form
        insulin = type == .insulin
        (shape, colors) = (form.look.shape, form.look.colors)
        (strength, strengthLabel, instructions, site) = ("", "", "", "")
        amount = form == .injection ? 0 : 1
        doseUnit = form == .liquid || form == .injection ? .ml : nil
        food = nil
        before = false
        offsets = [:]
        variable = false
        amounts = [:]
        stock = false
        if insulin { useInsulin(bedtime: false) }
    }

    mutating func useInsulin(bedtime: Bool) {
        form = .injection
        insulin = true
        doseUnit = .units
        (strength, strengthLabel) = ("", "")
        (shape, colors) = (form.look.shape, form.look.colors)
        kind = .daily
        routines = bedtime ? [.bed] : [.breakfast, .lunch, .dinner]
        times = []
        food = bedtime ? nil : .before
        before = !bedtime
        beforeMin = 15
        variable = !bedtime
        amounts = [:]
        offsets = [:]
        if bedtime { amount = 0 }
    }

    mutating func apply(_ p: Parsed) {
        if let f = p.form { select(MedicineType(f, insulin: f == .injection && p.doseUnit == .units)) }
        if !p.name.isEmpty { name = p.name }
        if let s = p.strength { (strengthLabel, strength, unit) = ("", plainNum(s.value), s.unit) }
        if let a = p.amount { amount = a }
        if let a = p.amounts {
            amounts = Dictionary(uniqueKeysWithValues: a.map { ($0.key.rawValue, plainNum($0.value)) })
            variable = Set(a.values).count > 1
        }
        if let u = p.doseUnit { doseUnit = u }
        if p.form == .injection, p.food == .before { beforeMin = 15 }
        if let n = p.everyDays { everyDays = n }
        if let f = p.food { (food, before) = (f, f == .before) }
        if let s = p.slots, !s.isEmpty {
            routines = s
            times = []
            kind = p.weekly ? .weekdays : p.everyDays != nil ? .interval : .daily
        }
        if p.prn { kind = .prn }
        if p.stat { (kind, once) = (.once, nowKey()) }
        if let d = p.days { (course, courseDays) = (true, d) }
    }

    func medicine(_ prev: Medicine? = nil) -> Medicine {
        let at = anchors
        let schedule: Schedule = switch kind {
        case .daily: .daily(at)
        case .weekdays: .weekdays(days, at)
        case .interval: .interval(everyDays: everyDays, start: start, at)
        case .cycle: .cycle(on: on, off: off, start: start, at)
        case .once: .once(once)
        case .prn: .prn(minGapH: limitGap ? gap : nil, maxPerDay: limitMax ? max : nil)
        }
        func clean(_ s: String) -> String? {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        let value = Double(strength) ?? 0
        return Medicine(
            id: prev?.id ?? String(UUID().uuidString.lowercased().prefix(8)),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            strength: value > 0 ? Strength(value: value, unit: unit) : nil,
            form: form,
            amount: variable && scheduled ? at.first?.amount ?? amount : amount,
            doseUnit: doseUnit,
            insulin: form == .injection ? insulin : nil,
            strengthLabel: clean(strengthLabel),
            instructions: clean(instructions),
            site: clean(site),
            food: food,
            look: Look(shape: shape, colors: Array(colors.prefix(2))),
            schedule: schedule,
            course: course && scheduled ? Course(start: start, days: courseDays) : nil,
            stock: stock ? Stock(count: count, refillAtDays: refill, pack: pack) : nil,
            notes: clean(notes),
            archived: prev?.archived,
            created: prev?.created ?? nowKey()
        )
    }

    var detailsProblem: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give it a name" }
        if !insulin, form != .cream, !(amount.isFinite && amount > 0) { return "Enter a dose greater than zero" }
        if form.wholeOnly, amount != amount.rounded() { return "Use a whole number for this medicine" }
        return nil
    }

    var problem: String? {
        if let d = detailsProblem { return d }
        let at = anchors
        func bad(_ n: Double?) -> Bool { !((n ?? .nan) > 0) }
        if scheduled, at.isEmpty { return "Pick at least one time" }
        if kind == .weekdays, days.isEmpty { return "Pick at least one day" }
        if variable, scheduled {
            if at.contains(where: { bad($0.amount) }) { return "Enter a dose for each reminder" }
        } else if bad(amount) { return "Enter a dose greater than zero" }
        if kind == .prn {
            if limitGap, bad(gap) { return "Enter the prescribed minimum gap" }
            if limitMax, max <= 0 { return "Enter the prescribed daily limit" }
        }
        if stock, count < 0 || !count.isFinite || bad(pack) { return "Enter a valid supply and refill" }
        if variable, form.wholeOnly, at.contains(where: { $0.amount != $0.amount?.rounded() }) { return "Use a whole number for each reminder" }
        if Set(times.map(\.t)).count != times.count { return "Each clock time must be different" }
        return nil
    }
}
