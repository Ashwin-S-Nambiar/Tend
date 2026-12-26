import Foundation

struct Reminder: Hashable, Identifiable {
    var key: String
    var at: Date
    var followUp: Bool
    var title: String
    var body: String
    var publicBody: String
    var id: String { followUp ? "\(key)+f" : key }
}

private func groupText(_ meds: [Medicine], _ g: DoseGroup) -> String {
    let list = g.doses.compactMap { d in meds.find(d.medId).map { ($0, d.amount ?? $0.amount) } }
    let foods = Set(list.compactMap(\.0.food))
    let food = foods.count == 1 ? ", \(foods.first!.text)" : ""
    return joinNames(list.map { "\($0.name) \(medicineDose($0, $1))" }) + "\(food)."
}

func reminders(_ meds: [Medicine], _ routines: [Routine], _ logs: [DoseLog], _ now: Date, away: Bool, days: Int = 3) -> [Reminder] {
    let active = meds.active
    let nk = nowKey(now)
    var out: [Reminder] = []
    for i in -1..<days {
        for g in groupsOn(active, routines, addDays(dueDay(nk), i)) where g.doses.contains(where: { doseState(logs, $0, nk).pending }) {
            let at = dueDate(snoozedUntil(g, logs, nk) ?? g.key)
            let body = groupText(active, g)
            let time = "\(fmtTime(g.key))\(away ? " home time" : "")"
            out.append(Reminder(key: g.key, at: at, followUp: false, title: "\(g.label) medicines", body: body, publicBody: "Time for your \(time) medicines"))
            out.append(Reminder(
                key: g.key, at: at.addingTimeInterval(1800), followUp: true, title: "Still due: \(g.label.lowercased())",
                body: "\(body.dropLast()), due at \(fmtTime(g.key)).", publicBody: "Your \(time) medicines are still due"
            ))
        }
    }
    return out.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
}

func armable(_ all: [Reminder], after now: Date, limit: Int, followUpDays: Int = 2) -> [Reminder] {
    let cut = now.addingTimeInterval(Double(followUpDays) * 86_400)
    return Array(all.filter { $0.at > now && (!$0.followUp || $0.at < cut) }.prefix(limit))
}
