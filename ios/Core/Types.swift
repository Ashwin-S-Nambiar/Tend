import Foundation

enum RoutineId: String, Codable, CaseIterable, Identifiable, Hashable {
    case wake, breakfast, lunch, dinner, bed
    var id: String { rawValue }

    var name: String {
        switch self {
        case .wake: "Wake up"
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .bed: "Bedtime"
        }
    }

    var scene: DayScene {
        switch self {
        case .wake, .breakfast: .morning
        case .lunch: .afternoon
        case .dinner: .evening
        case .bed: .night
        }
    }

    var isMeal: Bool { self != .wake && self != .bed }
}

struct Routine: Codable, Hashable {
    var id: RoutineId
    var weekday: String
    var weekend: String?

    static let defaults = [
        Routine(id: .wake, weekday: "07:00"),
        Routine(id: .breakfast, weekday: "08:00"),
        Routine(id: .lunch, weekday: "13:30"),
        Routine(id: .dinner, weekday: "20:30"),
        Routine(id: .bed, weekday: "22:30"),
    ]
}

enum Anchor: Hashable {
    case routine(RoutineId, offsetMin: Int, amount: Double? = nil)
    case time(String, amount: Double? = nil)

    var amount: Double? {
        switch self {
        case .routine(_, _, let a), .time(_, let a): a
        }
    }

    var routine: RoutineId? {
        if case .routine(let r, _, _) = self { r } else { nil }
    }

    var offset: Int? {
        if case .routine(_, let o, _) = self { o } else { nil }
    }
}

extension Anchor: Codable {
    private enum Key: String, CodingKey { case routine, offsetMin, time, amount }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let amount = try c.decodeIfPresent(Double.self, forKey: .amount)
        if let time = try c.decodeIfPresent(String.self, forKey: .time) {
            self = .time(time, amount: amount)
        } else {
            self = .routine(try c.decode(RoutineId.self, forKey: .routine), offsetMin: try c.decode(Int.self, forKey: .offsetMin), amount: amount)
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        switch self {
        case .routine(let r, let o, let a):
            try c.encode(r, forKey: .routine)
            try c.encode(o, forKey: .offsetMin)
            try c.encodeIfPresent(a, forKey: .amount)
        case .time(let t, let a):
            try c.encode(t, forKey: .time)
            try c.encodeIfPresent(a, forKey: .amount)
        }
    }
}

enum Schedule: Hashable {
    case daily([Anchor])
    case weekdays([Int], [Anchor])
    case interval(everyDays: Int, start: String, [Anchor])
    case once(String)
    case cycle(on: Int, off: Int, start: String, [Anchor])
    case prn(minGapH: Double? = nil, maxPerDay: Int? = nil)

    enum Kind: String, Codable, CaseIterable, Identifiable {
        case daily, weekdays, interval, prn, once, cycle
        var id: String { rawValue }
    }

    var kind: Kind {
        switch self {
        case .daily: .daily
        case .weekdays: .weekdays
        case .interval: .interval
        case .once: .once
        case .cycle: .cycle
        case .prn: .prn
        }
    }

    var anchors: [Anchor]? {
        switch self {
        case .daily(let at), .weekdays(_, let at), .interval(_, _, let at), .cycle(_, _, _, let at): at
        case .once, .prn: nil
        }
    }

    var isPrn: Bool { kind == .prn }

    func with(anchors at: [Anchor]) -> Schedule {
        switch self {
        case .daily: .daily(at)
        case .weekdays(let d, _): .weekdays(d, at)
        case .interval(let n, let s, _): .interval(everyDays: n, start: s, at)
        case .cycle(let on, let off, let s, _): .cycle(on: on, off: off, start: s, at)
        case .once, .prn: self
        }
    }
}

extension Schedule: Codable {
    private enum Key: String, CodingKey { case kind, at, days, everyDays, start, when, on, off, minGapH, maxPerDay }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        func at() throws -> [Anchor] { try c.decode([Anchor].self, forKey: .at) }
        switch try c.decode(Kind.self, forKey: .kind) {
        case .daily: self = .daily(try at())
        case .weekdays: self = .weekdays(try c.decode([Int].self, forKey: .days), try at())
        case .interval: self = .interval(everyDays: try c.decode(Int.self, forKey: .everyDays), start: try c.decode(String.self, forKey: .start), try at())
        case .once: self = .once(try c.decode(String.self, forKey: .when))
        case .cycle: self = .cycle(on: try c.decode(Int.self, forKey: .on), off: try c.decode(Int.self, forKey: .off), start: try c.decode(String.self, forKey: .start), try at())
        case .prn: self = .prn(minGapH: try c.decodeIfPresent(Double.self, forKey: .minGapH), maxPerDay: try c.decodeIfPresent(Int.self, forKey: .maxPerDay))
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(kind, forKey: .kind)
        try c.encodeIfPresent(anchors, forKey: .at)
        switch self {
        case .daily: break
        case .weekdays(let days, _): try c.encode(days, forKey: .days)
        case .interval(let n, let start, _):
            try c.encode(n, forKey: .everyDays)
            try c.encode(start, forKey: .start)
        case .once(let when): try c.encode(when, forKey: .when)
        case .cycle(let on, let off, let start, _):
            try c.encode(on, forKey: .on)
            try c.encode(off, forKey: .off)
            try c.encode(start, forKey: .start)
        case .prn(let gap, let most):
            try c.encodeIfPresent(gap, forKey: .minGapH)
            try c.encodeIfPresent(most, forKey: .maxPerDay)
        }
    }
}

enum StrengthUnit: String, Codable, Hashable {
    case mg, mcg, g, ml, iu = "IU", units
}

enum MedForm: String, Codable, Hashable {
    case tablet, capsule, liquid, drops, puff, injection, patch, cream
}

enum Food: String, Codable, CaseIterable, Hashable {
    case before, with, after, empty

    var text: String {
        switch self {
        case .before: "before food"
        case .with: "with food"
        case .after: "after food"
        case .empty: "on an empty stomach"
        }
    }
}

enum PillShape: String, Codable, Hashable { case cap, round, oval }

enum DoseUnit: String, Codable, CaseIterable, Hashable { case units, ml, mg, mcg }

struct Strength: Codable, Hashable {
    var value: Double
    var unit: StrengthUnit
}

struct Look: Codable, Hashable {
    var shape: PillShape
    var colors: [String]
}

struct Course: Codable, Hashable {
    var start: String
    var days: Int?
    var end: String?
}

struct Stock: Codable, Hashable {
    var count: Double
    var refillAtDays: Int
    var pack: Double
}

struct Medicine: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var strength: Strength?
    var form: MedForm
    var amount: Double
    var doseUnit: DoseUnit?
    var insulin: Bool?
    var strengthLabel: String?
    var instructions: String?
    var site: String?
    var food: Food?
    var look: Look
    var schedule: Schedule
    var course: Course?
    var stock: Stock?
    var notes: String?
    var archived: Bool?
    var created: String

    var isArchived: Bool { archived == true }
}

enum DoseStatus: String, Codable, Hashable { case taken, skipped, snoozed }

struct DoseLog: Codable, Hashable {
    var medId: String
    var due: String
    var status: DoseStatus
    var amount: Double?
    var at: String?
    var snoozeUntil: String?
}

enum DayScene: String, CaseIterable {
    case morning, afternoon, evening, night

    var name: String {
        switch self {
        case .morning: "Morning"
        case .afternoon: "Afternoon"
        case .evening: "Evening"
        case .night: "Bedtime"
        }
    }

    init(minute: Int) {
        self = switch minute {
        case ..<720: .morning
        case ..<1020: .afternoon
        case ..<1260: .evening
        default: .night
        }
    }
}

extension [Medicine] {
    func find(_ id: String) -> Medicine? { first { $0.id == id } }
    var active: [Medicine] { filter { !$0.isArchived } }
    var byCreation: [Medicine] {
        enumerated().sorted { ($0.element.created, $0.offset) < ($1.element.created, $1.offset) }.map(\.element)
    }
}
