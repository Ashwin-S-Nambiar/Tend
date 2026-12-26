import Foundation

private func stamp(_ d: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(identifier: "UTC")
    f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
    return f.string(from: d)
}

private func esc(_ s: String) -> String {
    s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: ",", with: "\\,")
        .replacingOccurrences(of: ";", with: "\\;").replacingOccurrences(of: "\n", with: "\\n")
}

func buildIcs(_ meds: [Medicine], _ routines: [Routine], days: Int = 30, now: Date = Clock.now()) -> String {
    let made = stamp(now)
    var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Tend//Medicines//EN", "CALSCALE:GREGORIAN", "X-WR-CALNAME:Tend"]
    for i in 0..<days {
        for g in groupsOn(meds, routines, addDays(dayKey(now), i)) {
            let list = g.doses.compactMap { d in meds.find(d.medId).map { ($0, d.amount ?? $0.amount) } }
            let start = dueDate(g.key)
            lines += [
                "BEGIN:VEVENT",
                "UID:\(g.key)-\(list.map(\.0.id).joined(separator: "-"))@tend.ashwin.co.in",
                "DTSTAMP:\(made)",
                "DTSTART:\(stamp(start))",
                "DTEND:\(stamp(start.addingTimeInterval(900)))",
                "SUMMARY:\(esc("\(g.label) medicines"))",
                "DESCRIPTION:\(esc(list.map { "\($0.name), \(doseLine($0, amount: $1))" }.joined(separator: "\n")))",
                "BEGIN:VALARM",
                "ACTION:DISPLAY",
                "DESCRIPTION:\(esc(list.map(\.0.name).joined(separator: ", ")))",
                "TRIGGER:PT0M",
                "END:VALARM",
                "END:VEVENT",
            ]
        }
    }
    return (lines + ["END:VCALENDAR"]).joined(separator: "\r\n")
}

struct Backup: Codable {
    var app: String
    var version: Int
    var exported: String
    var name: String?
    var routines: [Routine]?
    var meds: [Medicine]
    var logs: [DoseLog]
}

struct NotABackup: Error {}

func exportBackup(_ book: Book, _ routines: [Routine], name: String = "", now: Date = Clock.now()) throws -> Data {
    let e = JSONEncoder()
    e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try e.encode(Backup(app: "tend", version: 1, exported: now.ISO8601Format(), name: name.isEmpty ? nil : name, routines: routines, meds: book.meds, logs: book.logs))
}

func readBackup(_ data: Data) throws -> Backup {
    guard let b = try? JSONDecoder().decode(Backup.self, from: data), b.app == "tend" else { throw NotABackup() }
    return b
}

func doctorCardText(_ meds: [Medicine], _ date: String) -> String {
    (["My medicines, \(date)", ""] + meds.map { m in
        "• \(m.name), \(doseLine(m)). \(scheduleText(m.schedule)).\(m.notes.map { " \($0)" } ?? "")"
    }).joined(separator: "\n")
}
