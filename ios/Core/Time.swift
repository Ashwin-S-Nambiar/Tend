import Foundation

enum Clock {
    static var now: () -> Date = { Date() }
    static var deviceZone: () -> TimeZone = { .current }
    static var use24h = false
    private static var home: TimeZone?

    static func setZone(_ next: TimeZone?) {
        home = next?.identifier == deviceZone().identifier ? nil : next
    }

    static var zone: TimeZone { home ?? deviceZone() }
    static var keepingHome: Bool { zone.identifier != deviceZone().identifier }

    static func followDevice() {
        use24h = !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "a").contains("a")
    }
}

private func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

struct Civil: Hashable {
    var y: Int, m: Int, d: Int

    init(y: Int, m: Int, d: Int) { (self.y, self.m, self.d) = (y, m, d) }

    init(_ key: String) {
        let p = key.split(separator: "-").map { Int($0) }
        self.init(y: p.count > 0 ? p[0] ?? 1970 : 1970, m: p.count > 1 ? p[1] ?? 1 : 1, d: p.count > 2 ? p[2] ?? 1 : 1)
    }

    init(epoch: Int) {
        let z = epoch + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let month = mp < 10 ? mp + 3 : mp - 9
        self.init(y: yoe + era * 400 + (month <= 2 ? 1 : 0), m: month, d: doy - (153 * mp + 2) / 5 + 1)
    }

    var epoch: Int {
        let yy = m <= 2 ? y - 1 : y
        let era = (yy >= 0 ? yy : yy - 399) / 400
        let yoe = yy - era * 400
        let doy = (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1
        return era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
    }

    var key: String { "\(y)-\(pad(m))-\(pad(d))" }
}

func instant(_ day: Civil, minute: Int, in zone: TimeZone) -> Date {
    let wall = Double(day.epoch * 86_400 + minute * 60)
    func offset(_ t: Double) -> Double { Double(zone.secondsFromGMT(for: Date(timeIntervalSince1970: t))) }
    let before = offset(wall - 86_400), after = offset(wall + 86_400)
    for o in [before, after] where offset(wall - o) == o { return Date(timeIntervalSince1970: wall - o) }
    return Date(timeIntervalSince1970: wall - before)
}

private func wall(_ at: Date, _ zone: TimeZone) -> (Civil, Int) {
    let s = Int(at.timeIntervalSince1970.rounded(.down)) + zone.secondsFromGMT(for: at)
    let day = Int((Double(s) / 86_400).rounded(.down))
    return (Civil(epoch: day), (s - day * 86_400) / 60)
}

func dayKey(_ at: Date = Clock.now()) -> String { wall(at, Clock.zone).0.key }
func addDays(_ key: String, _ n: Int) -> String { Civil(epoch: Civil(key).epoch + n).key }
func dayDiff(_ from: String, _ to: String) -> Int { Civil(to).epoch - Civil(from).epoch }
func weekday(_ key: String) -> Int { ((Civil(key).epoch + 4) % 7 + 7) % 7 }
func isWeekend(_ key: String) -> Bool { [0, 6].contains(weekday(key)) }

func toMin(_ hhmm: some StringProtocol) -> Int {
    let p = hhmm.split(separator: ":").map { Int($0) ?? 0 }
    return (p.first ?? 0) * 60 + (p.count > 1 ? p[1] : 0)
}

func fromMin(_ min: Int) -> String {
    let m = Swift.min(max(min, 0), 1439)
    return "\(pad(m / 60)):\(pad(m % 60))"
}

func dueKey(_ day: String, _ hhmm: String) -> String { "\(day)T\(hhmm)" }
func dueDay(_ due: String) -> String { String(due.prefix(10)) }

func dueTime(_ due: String) -> String {
    guard let t = due.firstIndex(of: "T") else { return "00:00" }
    return String(due[due.index(after: t)...].prefix(5))
}

func dueDate(_ due: String) -> Date { instant(Civil(dueDay(due)), minute: toMin(dueTime(due)), in: Clock.zone) }

func nowKey(_ at: Date = Clock.now()) -> String {
    let (day, min) = wall(at, Clock.zone)
    return dueKey(day.key, fromMin(min))
}

func hour(_ at: Date = Clock.now()) -> Int { wall(at, Clock.deviceZone()).1 / 60 }

func clockText(_ minute: Int) -> String {
    let h = minute / 60 % 24, m = pad(minute % 60)
    if Clock.use24h { return "\(h):\(m)" }
    return "\(h % 12 == 0 ? 12 : h % 12):\(m)\u{00A0}\(h < 12 ? "AM" : "PM")"
}

func fmtTime(_ at: String) -> String { clockText(toMin(at.contains("T") ? dueTime(at) : String(at.prefix(5)))) }
func fmtTime(_ at: Date) -> String { clockText(wall(at, Clock.zone).1) }
func fmtHere(_ due: String) -> String { clockText(wall(dueDate(due), Clock.deviceZone()).1) }
func fmtHere(_ at: Date) -> String { clockText(wall(at, Clock.deviceZone()).1) }

private var formatters: [String: DateFormatter] = [:]
private let formatLock = NSLock()

func fmtDay(_ key: String, _ pattern: String) -> String {
    formatLock.lock()
    defer { formatLock.unlock() }
    let f = formatters[pattern] ?? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = pattern
        formatters[pattern] = f
        return f
    }()
    return f.string(from: Date(timeIntervalSince1970: Double(Civil(key).epoch * 86_400)))
}

func relDay(_ key: String, _ today: String = dayKey()) -> String {
    switch dayDiff(today, key) {
    case 0: "today"
    case 1: "tomorrow"
    case -1: "yesterday"
    case 2...6: fmtDay(key, "EEEE")
    default: fmtDay(key, "d MMM")
    }
}

func relDayAfterTime(_ key: String, _ today: String = dayKey()) -> String {
    let r = relDay(key, today)
    return r == "today" ? "" : r.first!.isNumber ? " on \(r)" : " \(r)"
}

func zoneName(_ z: String) -> String { (z.split(separator: "/").last.map(String.init) ?? z).replacingOccurrences(of: "_", with: " ") }

func zoneGap(_ a: TimeZone, _ b: TimeZone, at: Date = Clock.now()) -> Int {
    Int((Double(a.secondsFromGMT(for: at) - b.secondsFromGMT(for: at)) / 60).rounded())
}

func gapText(_ min: Int) -> String {
    let h = abs(min) / 60, r = abs(min) % 60
    let size = r == 0 ? "\(h) h" : r == 30 ? "\(h)½ h" : "\(h) h \(r) min"
    return "\(size) \(min > 0 ? "ahead of" : "behind")"
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
