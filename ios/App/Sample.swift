#if DEBUG
import Foundation

@MainActor
enum Sample {
    static func run(_ name: String) {
        switch name {
        case "welcome": Store.shared.update { $0 = Stored() }
        case "sample", "night": load(night: name == "night")
        default:
            let ahead = dueDate("\(dayKey())T\(name)").timeIntervalSinceNow
            Clock.now = { Date.now.addingTimeInterval(ahead) }
        }
        Router.shared.panel = nil
        Router.shared.tick()
    }

    private static func load(night: Bool) {
        let today = dayKey()
        let made = "\(addDays(today, -80))T08:00"
        func at(_ ids: RoutineId...) -> [Anchor] { ids.map { .routine($0, offsetMin: 0) } }
        let blue = Look(shape: .oval, colors: ["#8fc6e8"])
        let meds = [
            Medicine(id: "met", name: "Metformin", strength: Strength(value: 500, unit: .mg), form: .tablet, amount: 1, food: .after, look: Look(shape: .round, colors: ["#ffffff"]), schedule: .daily(at(.breakfast, .dinner)), stock: Stock(count: 6, refillAtDays: 7, pack: 30), created: made),
            Medicine(id: "api", name: "Apidra", form: .injection, amount: 14, doseUnit: .units, insulin: true, food: .before, look: blue, schedule: .daily([.routine(.breakfast, offsetMin: -15, amount: 14), .routine(.lunch, offsetMin: -15, amount: 8), .routine(.dinner, offsetMin: -15, amount: 6)]), stock: Stock(count: 212, refillAtDays: 7, pack: 300), created: made),
            Medicine(id: "lan", name: "Lantus", form: .injection, amount: 24, doseUnit: .units, insulin: true, look: blue, schedule: .daily(at(.bed)), created: made),
            Medicine(id: "amx", name: "Amoxicillin", strength: Strength(value: 500, unit: .mg), form: .capsule, amount: 1, food: .after, look: Look(shape: .cap, colors: ["#e9a23b", "#f6d57a"]), schedule: .daily(at(.breakfast, .lunch, .dinner)), course: Course(start: addDays(today, -2), days: 5), created: made),
            Medicine(id: "d3", name: "Vitamin D3", strength: Strength(value: 60000, unit: .iu), form: .capsule, amount: 1, look: Look(shape: .cap, colors: ["#f2c230", "#f2c230"]), schedule: .weekdays([6], at(.breakfast)), created: made),
            Medicine(id: "par", name: "Paracetamol", strength: Strength(value: 650, unit: .mg), form: .tablet, amount: 1, look: Look(shape: .oval, colors: ["#ffffff"]), schedule: .prn(minGapH: 6, maxPerDay: 4), created: made),
        ]
        let now = nowKey()
        var logs: [DoseLog] = []
        for i in (night ? 0 : 1)...80 {
            for (n, d) in dosesOn(meds, Store.shared.routines, addDays(today, -i)).enumerated() where d.due <= now {
                if i > 7, (i * 7 + n * 3) % 23 == 0 { continue }
                let skipped = (i * 5 + n) % 17 == 0
                logs.append(DoseLog(medId: d.medId, due: d.due, status: skipped ? .skipped : .taken, amount: d.amount, at: skipped ? d.due : String(d.due.dropLast()) + "4"))
            }
        }
        Store.shared.update { $0.meds = meds; $0.logs = logs; $0.settings.onboarded = true }
    }
}
#endif
