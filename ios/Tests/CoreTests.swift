import Foundation
import Testing
@testable import Tend

private func local(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date { instant(Civil(y: y, m: m, d: d), minute: h * 60 + mi, in: Clock.zone) }
private func resetClock(_ device: String = "Asia/Kolkata") {
    Clock.deviceZone = { TimeZone(identifier: device)! }
    Clock.setZone(nil)
    Clock.use24h = false
}

private let base = Medicine(id: "x", name: "x", form: .tablet, amount: 1, look: Look(shape: .round, colors: ["#fff"]), schedule: .daily([]), created: "2026-10-01T00:00")
private func with(_ change: (inout Medicine) -> Void) -> Medicine { var m = base; change(&m); return m }
private func br(_ o: Int = 0) -> Anchor { .routine(.breakfast, offsetMin: o) }
private func di(_ o: Int = 0) -> Anchor { .routine(.dinner, offsetMin: o) }
private let bed = Anchor.routine(.bed, offsetMin: 0)
private let routines = Routine.defaults
private let metformin = with { $0.id = "m"; $0.name = "Metformin"; $0.schedule = .daily([br(), di()]); $0.stock = Stock(count: 14, refillAtDays: 7, pack: 15) }

@Suite(.serialized) struct CoreTests {
    init() { resetClock() }

    @Test func `routines expand into due times, weekends and offsets included`() {
        #expect(dosesOn([metformin], routines, "2026-10-17").map(\.due) == ["2026-10-17T08:00", "2026-10-17T20:30"])
        let late = routines.map { r in var r = r; if r.id == .breakfast { r.weekend = "09:30" }; return r }
        #expect(dosesOn([metformin], late, "2026-10-17")[0].due == "2026-10-17T09:30")
        #expect(dosesOn([metformin], late, "2026-10-19")[0].due == "2026-10-19T08:00")
        #expect(dosesOn([with { $0.schedule = .daily([br(-30)]) }], routines, "2026-10-17")[0].due == "2026-10-17T07:30")
    }

    @Test func `doses at one time share a group`() {
        let d3 = with { $0.id = "d"; $0.schedule = .weekdays([6], [br()]) }
        let amox = with { $0.id = "a"; $0.schedule = .daily([bed]); $0.course = Course(start: "2026-10-15", days: 5) }
        let groups = groupsOn([metformin, d3, amox], routines, "2026-10-17")
        #expect(groups.map(\.label) == ["Morning", "Evening", "Bedtime"])
        #expect(groups.map(\.doses.count) == [2, 1, 1])
        #expect(dosesOn([amox], routines, "2026-10-19").count == 1)
        #expect(dosesOn([amox], routines, "2026-10-20").isEmpty)
        #expect(courseDay(amox, "2026-10-17") == CourseDay(n: 3, total: 5, end: "2026-10-19"))
    }

    @Test(arguments: [("2026-10-21", 1), ("2026-10-22", 0), ("2026-10-29", 1)])
    func `cycles`(day: String, count: Int) {
        let m = with { $0.schedule = .cycle(on: 21, off: 7, start: "2026-10-01", [.time("09:00")]) }
        #expect(dosesOn([m], routines, day).count == count)
    }

    @Test(arguments: [("2026-10-04", 1), ("2026-10-05", 0)])
    func `intervals`(day: String, count: Int) {
        let m = with { $0.schedule = .interval(everyDays: 3, start: "2026-10-01", [.time("09:00")]) }
        #expect(dosesOn([m], routines, day).count == count)
    }

    @Test func `doses nobody logged stay on Today, yesterday's included`() {
        let logs = [DoseLog(medId: "m", due: "2026-10-16T08:00", status: .taken, at: "2026-10-16T08:00")]
        let t = TodayModel(meds: [metformin], routines: routines, logs: logs, now: local(2026, 10, 17, 11))
        #expect(t.missed.map(\.key) == ["2026-10-16T20:30", "2026-10-17T08:00"])
        #expect(t.past.isEmpty)
        let book = Book(meds: [metformin], logs: logs)
        let o = takeOnTime(book, t.missed.flatMap(\.doses), "All")!
        #expect(o.message == "2 doses logged on time")
        #expect(o.book.logs.suffix(2).map(\.at) == ["2026-10-16T20:30", "2026-10-17T08:00"])
        #expect(o.book.meds[0].stock?.count == 12)
        #expect(o.undo(o.book) == book)
        #expect(TodayModel(meds: [metformin], routines: routines, logs: o.book.logs, now: local(2026, 10, 17, 11)).missed.isEmpty)
    }

    @Test func `gaps read as ago, in, after and before`() {
        #expect(fmtGap("2026-10-17T08:00", local(2026, 10, 17, 8, 40)) == "40 min ago")
        #expect(fmtGap("2026-10-17T08:00", local(2026, 10, 17, 6, 50)) == "in 1 h 10 min")
        #expect(fmtGap("2026-10-17T08:00", local(2026, 10, 17, 8, 3)) == nil)
        #expect(fmtDrift("2026-10-17T08:00", "2026-10-17T08:47") == "47 min after")
        #expect(fmtDrift("2026-10-17T08:00", "2026-10-17T07:40") == "20 min before")
        #expect(fmtDrift("2026-10-17T08:00", "2026-10-17T08:10") == nil)
    }

    @Test func `a group moves from upcoming to due to not logged`() {
        let g = groupsOn([metformin], routines, "2026-10-17")
        #expect(groupState(g[0], [], local(2026, 10, 17, 7, 59), next: g[1]) == .upcoming)
        #expect(groupState(g[0], [], local(2026, 10, 17, 8, 5), next: g[1]) == .due)
        #expect(groupState(g[0], [], local(2026, 10, 17, 10, 1), next: g[1]) == .unlogged)
        let taken = [DoseLog(medId: "m", due: g[0].key, status: .taken, at: "2026-10-17T08:02")]
        #expect(groupState(g[0], taken, local(2026, 10, 17, 8, 5), next: g[1]) == .done)
        let snoozed = [DoseLog(medId: "m", due: g[0].key, status: .snoozed, snoozeUntil: "2026-10-17T08:15")]
        #expect(groupState(g[0], snoozed, local(2026, 10, 17, 8, 10)) == .snoozed)
        #expect(groupState(g[0], snoozed, local(2026, 10, 17, 8, 16)) == .due)
    }

    @Test func `when needed respects the gap and the daily limit`() {
        let prn = with { $0.id = "p"; $0.schedule = .prn(minGapH: 6, maxPerDay: 2) }
        let now = local(2026, 10, 17, 12)
        #expect(prnState(prn, [], now)!.canTake)
        let one = [DoseLog(medId: "p", due: "2026-10-17T09:00", status: .taken, at: "2026-10-17T09:00")]
        #expect(prnState(prn, one, now)?.nextAt == "2026-10-17T15:00")
        let two = one + [DoseLog(medId: "p", due: "2026-10-17T15:00", status: .taken, at: "2026-10-17T15:00")]
        #expect(prnState(prn, two, local(2026, 10, 17, 22))!.full)
    }

    @Test func `stock, new medicines and the spring-forward gap`() {
        #expect(stockInfo(metformin, routines, "2026-10-17") == StockInfo(count: 14, days: 7, low: true))
        var m = metformin
        m.created = "2026-10-17T08:02"
        #expect(dosesOn([m], routines, "2026-10-17")[0].due == "2026-10-17T08:00")
        m.created = "2026-10-17T12:30"
        #expect(dosesOn([m], routines, "2026-10-17")[0].due == "2026-10-17T20:30")
        resetClock("Europe/London")
        m.created = "2026-10-01T00:00"
        m.schedule = .daily([.time("01:30"), .time("09:00")])
        #expect(dosesOn([m], routines, "2027-03-28").count == 2)
    }

    @Test func `home time plans reminders at home instants while away`() {
        resetClock("Europe/London")
        Clock.setZone(TimeZone(identifier: "Asia/Kolkata"))
        let now = ISO8601DateFormatter().date(from: "2026-10-17T06:00:00Z")!
        let r = reminders([metformin], routines, [], now, away: true, days: 1).filter { $0.at > now }
        #expect(r[0].key == "2026-10-17T20:30")
        #expect(r[0].at.ISO8601Format() == "2026-10-17T15:00:00Z")
        #expect(r[0].publicBody.contains("home time"))
        #expect(nowKey(ISO8601DateFormatter().date(from: "2026-10-17T07:00:00Z")!) == "2026-10-17T12:30")
        #expect(dayKey(ISO8601DateFormatter().date(from: "2026-10-17T20:00:00Z")!) == "2026-10-18")
    }

    @Test(arguments: [("Asia/Kolkata", "2026-10-17", "02:30"), ("Europe/London", "2026-10-17", "07:00"), ("Europe/London", "2026-12-17", "08:00"), ("America/New_York", "2026-10-17", "12:00")])
    func `wall times become the right instant`(zone: String, day: String, utc: String) {
        #expect(instant(Civil(day), minute: 480, in: TimeZone(identifier: zone)!).ISO8601Format() == "\(day)T\(utc):00Z")
    }

    @Test func `days and times in words`() {
        #expect(addDays("2026-10-31", 1) == "2026-11-01")
        #expect(addDays("2027-03-01", -1) == "2027-02-28")
        #expect(Civil(epoch: Civil("2028-02-29").epoch).key == "2028-02-29")
        #expect(weekday("2026-10-17") == 6)
        #expect(fmtTime("08:00") == "8:00\u{A0}AM")
        #expect(fmtTime("2026-10-19T22:30") == "10:30\u{A0}PM")
        #expect(fmtTime("00:15") == "12:15\u{A0}AM")
        Clock.use24h = true
        #expect(fmtTime("22:30") == "22:30")
        #expect(relDayAfterTime("2026-10-19", "2026-10-19") == "")
        #expect(relDayAfterTime("2026-10-20", "2026-10-19") == " tomorrow")
        #expect(relDayAfterTime("2026-10-30", "2026-10-19") == " on 30 Oct")
    }

    @Test func `the last seven days end today`() {
        let week = lastDays([metformin], routines, [], local(2026, 10, 19, 9))
        #expect(week.first?.day == "2026-10-13")
        #expect(week.last?.today == true)
        #expect(week.last?.total == 2)
    }
}

@Suite(.serialized) struct ActionTests {
    init() { resetClock() }
    let book = Book(meds: [metformin])
    var morning: DoseGroup { groupsOn(book.meds, routines, "2026-10-19")[0] }

    @Test func `taking logs and counts, undo puts both back`() throws {
        let o = try #require(take(book, morning.doses, "Morning", at: "2026-10-19T08:04"))
        #expect(o.book.meds[0].stock?.count == 13)
        #expect(o.message == "Metformin taken")
        #expect(o.undo(o.book) == book)
        #expect(take(o.book, morning.doses, "Morning") == nil)
        let s = try #require(skip(o.book, morning.doses, "Morning"))
        #expect(s.book.meds[0].stock?.count == 14)
        #expect(s.message == "Metformin skipped")
        let more = refill(o.book, o.book.meds[0]).book
        #expect(o.undo(more).meds[0].stock?.count == 29)
    }

    @Test func `snooze moves from the due time when early`() throws {
        let o = try #require(snooze(book, morning, minutes: 10, now: local(2026, 10, 19, 7)))
        #expect(o.book.logs[0].snoozeUntil == "2026-10-19T08:10")
    }

    @Test func `follow-ups come thirty minutes after an open reminder`() throws {
        let now = local(2026, 10, 19, 7)
        let r = reminders(book.meds, routines, [], now, away: false, days: 1).filter { $0.key.hasPrefix("2026-10-19") }
        #expect(r.map(\.id) == ["2026-10-19T08:00", "2026-10-19T08:00+f", "2026-10-19T20:30", "2026-10-19T20:30+f"])
        #expect(r[0].body == "Metformin 1 tablet.")
        #expect(r[1].body == "Metformin 1 tablet, due at 8:00\u{A0}AM.")
        let logged = try #require(take(book, morning.doses, "Morning", at: "2026-10-19T08:04")).book
        let after = reminders(logged.meds, routines, logged.logs, local(2026, 10, 19, 8, 5), away: false, days: 1).filter { $0.key.hasPrefix("2026-10-19") }
        #expect(after.map(\.id) == ["2026-10-19T20:30", "2026-10-19T20:30+f"])
    }

    @Test func `the armed plan stays inside the system limit and keeps first reminders`() {
        let now = local(2026, 10, 19, 7)
        let many = with { $0.schedule = .daily([br(), .routine(.lunch, offsetMin: 0), di(), bed, .time("16:00")]) }
        Clock.now = { now }
        defer { Clock.now = { Date() } }
        var s = Stored()
        s.meds = [many, metformin]
        let armed = Notifier.requests(s, now: now)
        #expect(armed.count <= 64)
        #expect(Set(armed.map(\.identifier)).count == armed.count)
        #expect(armed.contains { $0.identifier == "rearm" })
        #expect(armed.contains { $0.identifier == "2026-10-26T08:00" })
        #expect(!armed.contains { $0.identifier == "2026-10-26T08:00+f" })
    }

    @Test func `history gives every dose a status`() {
        let asNeeded = with { $0.id = "p"; $0.name = "Paracetamol"; $0.schedule = .prn() }
        let now = local(2026, 10, 10, 12)
        let logs = [
            DoseLog(medId: "m", due: "2026-10-08T08:00", status: .taken, amount: 1, at: "2026-10-08T08:12"),
            DoseLog(medId: "m", due: "2026-10-08T20:30", status: .skipped),
            DoseLog(medId: "p", due: "2026-10-09T15:00", status: .taken, amount: 1, at: "2026-10-09T15:00"),
            DoseLog(medId: "m", due: "2026-10-09T09:15", status: .taken, amount: 2, at: "2026-10-09T09:20"),
        ]
        let all = entries([metformin, asNeeded], routines, logs, Period(from: "2026-10-08", to: "2026-10-10"), now)
        let t = Tally(all)
        #expect(all.first?.status == .ahead)
        #expect((t.taken, t.skipped, t.missed) == (2, 1, 3))
        #expect(all.contains { $0.prn })
        #expect(all.first { $0.due == "2026-10-09T09:15" }?.amount == 2)
    }

    @Test func `changing an entry keeps the stock right and undoes`() throws {
        let missed = try #require(entries(book.meds, routines, [], Period(from: "2026-10-08", to: "2026-10-08"), local(2026, 10, 10, 12)).last)
        #expect(missed.status == .missed)
        let taken = record(book, missed, .taken)
        #expect(taken.book.meds[0].stock?.count == 13)
        let again = record(taken.book, missed, .taken, at: "2026-10-08T09:00")
        #expect(again.book.meds[0].stock?.count == 13)
        let skipped = record(again.book, missed, .skipped)
        #expect(skipped.book.meds[0].stock?.count == 14)
        #expect(skipped.undo(skipped.book) == again.book)
        let cleared = erase(taken.book, missed)
        #expect(cleared.book == book)
        #expect(cleared.undo(cleared.book) == taken.book)
    }

    @Test func `periods and csv`() {
        #expect(Period.last(7, back: 1, today: "2026-10-10") == Period(from: "2026-09-27", to: "2026-10-03"))
        #expect(Period.month(back: 8, today: "2026-10-31") == Period(from: "2026-02-01", to: "2026-02-28"))
        #expect(Period.month(today: "2026-12-05") == Period(from: "2026-12-01", to: "2026-12-31"))
        let odd = with { $0.id = "m"; $0.name = "=Vitamin B, complex"; $0.schedule = .daily([br()]) }
        let all = entries([odd], routines, [DoseLog(medId: "m", due: "2026-10-08T08:00", status: .taken, amount: 1, at: "2026-10-08T08:12")], Period(from: "2026-10-08", to: "2026-10-08"), local(2026, 10, 10, 12))
        #expect(historyCsv([odd], all).components(separatedBy: "\n")[1] == "2026-10-08,08:00,\"'=Vitamin B, complex\",1 tablet,Taken,2026-10-08 08:12")
    }
}

@Suite(.serialized) struct WordTests {
    init() { resetClock() }

    @Test func `amounts and dose lines`() {
        #expect(fmtNum(0.5) == "0.5")
        #expect(fmtNum(60000) == "60,000")
        #expect(fmtAmount(1.5) == "1½")
        #expect(medicineDose(with { $0.amount = 0.5 }) == "½ tablet")
        #expect(medicineDose(with { $0.form = .liquid; $0.amount = 5 }) == "5 ml")
        #expect(doseLine(with { $0.strength = Strength(value: 500, unit: .mg); $0.food = .after }) == "500 mg · 1 tablet · after food")
        let split = with { $0.strength = Strength(value: 500, unit: .mg); $0.food = .after }
        #expect(doseText(split) == "1 tablet")
        #expect(doseNote(split, extra: "day 3 of 5") == "500 mg · after food · day 3 of 5")
        #expect(doseNote(with { $0.strength = nil; $0.food = nil }) == "")
        #expect(keepTogether("due 8:30 AM · 1 h 42 min after") == "due\u{a0}8:30\u{a0}AM\u{a0}· 1\u{a0}h\u{a0}42\u{a0}min\u{a0}after")
        #expect(keepTogether("the back of the upper left arm") == "the back of the upper left arm")
    }

    @Test func `schedules in plain words`() {
        #expect(anchorText(br(-30)) == "30 min before breakfast")
        #expect(anchorText(.routine(.wake, offsetMin: 0)) == "on waking")
        #expect(scheduleText(.daily([di(), br()])) == "Every day, at breakfast and dinner")
        #expect(scheduleText(.daily([br(-15), di(-15), bed])) == "Every day, 15 min before breakfast and dinner, and at bedtime")
        #expect(scheduleText(.weekdays([6], [br()])) == "Saturdays, at breakfast")
        #expect(midLine(.weekdays([6], [br()])) == "Saturdays")
        #expect(midLine(.daily([br(), br()])) == "twice a day")
    }

    @Test func `shorthand`() {
        let p = parse("Metformin 500mg 1-0-1 PC")
        #expect(echo(p) == ["Metformin", "500 mg", "1 morning, 1 night", "after food"])
        #expect(p.understood)
        #expect(parse("Cap Omez 20mg 1-0-0 AC").form == .capsule)
        let calpol = parse("Syp Calpol 5ml TDS x 3 days")
        #expect((calpol.amount, calpol.strength, calpol.days) == (5, nil, 3))
        #expect(echo(parse("Tab Dolo 650mg SOS")) == ["Dolo", "650 mg", "only when needed"])
        #expect(parse("Tab Clonazepam .5mg HS").strength == Strength(value: 0.5, unit: .mg))
        #expect(parse("Insulin 10 u 1-0-1").strength == Strength(value: 10, unit: .units))
        #expect(parse("Tab Thyronorm ½-0-0-1").slots == [.breakfast, .bed])
        #expect(parse("Amoxicillin 500mg 1-1-1 for 2 weeks").days == 14)
        #expect(!parse("Metformin").understood)
        #expect(parse("Vitamin D3 60000 IU weekly").name == "Vitamin D3")
        #expect(shorthandFromScan(["Dr. A Rao, MBBS", "Rx", "Tab Metformin 500mg 1-0-1 PC", "Review in 1 month"]) == "Tab Metformin 500mg 1-0-1 PC")
        #expect(shorthandFromScan(["Metformin 500mg", "1-0-1", "x"]) == "Metformin 500mg 1-0-1")
    }
}

@Suite(.serialized) struct DraftTests {
    init() { resetClock() }

    private func apidra() -> Medicine {
        var d = Draft()
        d.useInsulin(bedtime: false)
        d.name = "Apidra"
        d.amounts = ["breakfast": "14", "lunch": "8", "dinner": "6"]
        var m = d.medicine()
        m.created = "2026-10-01T00:00"
        return m
    }

    @Test func `meal-time insulin needs an amount at every meal`() {
        var d = Draft()
        d.useInsulin(bedtime: false)
        d.name = "Apidra"
        #expect(d.problem?.contains("each reminder") == true)
        d.amounts = ["breakfast": "14", "lunch": "8", "dinner": "6"]
        #expect(d.problem == nil)
        d.amounts["lunch"] = "0"
        #expect(d.problem?.contains("each reminder") == true)
    }

    @Test func `differing doses repeat daily and survive editing`() {
        let m = apidra()
        #expect(dosesOn([m], routines, "2026-10-18").map(\.due) == ["2026-10-18T07:45", "2026-10-18T13:15", "2026-10-18T20:15"])
        #expect(dosesOn([m], routines, "2026-10-18").map(\.amount) == [14, 8, 6])
        #expect(perDay(m, routines, "2026-10-18") == 28)
        var more = m
        more.schedule = .daily(m.schedule.anchors! + [.time("23:00", amount: 2)])
        #expect(Draft(more).medicine(more) == more)
    }

    @Test func `a reminder before a midnight meal crosses the day`() {
        let early = routines.map { r in var r = r; if r.id == .breakfast { r.weekday = "00:05" }; return r }
        #expect(dosesOn([apidra()], early, "2026-10-19").contains { $0.due == "2026-10-19T23:50" && $0.amount == 14 })
    }

    @Test func `shorthand fills the draft`() {
        var d = Draft()
        d.apply(parse("Inj Apidra 14-8-6 units AC"))
        #expect(d.beforeMin == 15)
        #expect(d.problem == nil)
        #expect(d.medicine().schedule.anchors?.map(\.amount) == [14, 8, 6])
        var l = Draft()
        l.apply(parse("Inj Lantus 24 units HS"))
        #expect((l.amount, l.doseUnit, l.routines) == (24, .units, [.bed]))
    }

    @Test func `changing type clears settings that no longer fit`() {
        var d = Draft(apidra())
        d.stock = true
        d.select(.cream)
        #expect(!d.insulin && d.food == nil && !d.variable && !d.stock && d.amounts.isEmpty)
        d.name = "Hydrocortisone"
        d.instructions = "Thin layer"
        d.site = "Affected arm"
        d.strengthLabel = "1%"
        let m = d.medicine()
        #expect(doseLine(m) == "1% · Thin layer · Affected arm")
        #expect(Draft(m).medicine(m) == m)
    }

    @Test func `when-needed limits are only what was prescribed`() {
        var d = Draft()
        d.select(.puff)
        d.name = "Inhaler"
        d.kind = .prn
        #expect(d.medicine().schedule == .prn())
        d.limitGap = true
        #expect(d.problem?.contains("minimum gap") == true)
        d.gap = 4
        d.limitMax = true
        #expect(d.problem?.contains("daily limit") == true)
        d.max = 3
        #expect(d.problem == nil)
        #expect(d.medicine().schedule == .prn(minGapH: 4, maxPerDay: 3))
    }
}

@Suite(.serialized) struct BackupTests {
    @Test func `the name travels with the backup and old backups have none`() throws {
        let out = try exportBackup(Book(meds: [], logs: []), [], name: "Asha")
        #expect(try readBackup(out).name == "Asha")
        let old = Data(#"{"app":"tend","version":1,"exported":"","meds":[],"logs":[]}"#.utf8)
        #expect(try readBackup(old).name == nil)
    }

    @Test func `names are tidied before they reach the greeting`() {
        #expect(tidyName("  Asha   Rao \n") == "Asha Rao")
        #expect(tidyName(String(repeating: "a", count: 40)).count == 24)
        #expect(tidyName("   ").isEmpty)
        #expect(greeting(9, name: "") == "Good morning")
        #expect(greeting(18, name: "Asha") == "Good evening, Asha")
    }

    init() { resetClock() }

    private let android = """
    {"app":"tend","version":1,"exported":"2026-10-19T03:00:00.000Z",
     "routines":[{"id":"breakfast","weekday":"08:00","weekend":"09:30"}],
     "meds":[
      {"id":"a1","name":"Apidra","form":"injection","amount":14.0,"doseUnit":"units","insulin":true,"look":{"shape":"oval","colors":["#8fc6e8"]},"food":"before",
       "schedule":{"kind":"daily","at":[{"routine":"breakfast","offsetMin":-15,"amount":14.0},{"routine":"lunch","offsetMin":-15,"amount":8.0},{"time":"23:00","amount":2.0}]},
       "stock":{"count":212.0,"refillAtDays":7,"pack":300.0},"created":"2026-10-01T09:00"},
      {"id":"p1","name":"Paracetamol","strength":{"value":650,"unit":"mg"},"form":"tablet","amount":1,"look":{"shape":"oval","colors":["#ffffff"]},
       "schedule":{"kind":"prn","minGapH":6,"maxPerDay":4},"created":"2026-10-02T10:00","futureField":true}],
     "logs":[{"medId":"a1","due":"2026-10-18T07:45","status":"taken","amount":14,"at":"2026-10-18T07:48"},
             {"medId":"a1","due":"2026-10-18T13:15","status":"snoozed","snoozeUntil":"2026-10-18T13:25"}]}
    """

    @Test func `reads an Android backup and writes one Android can read`() throws {
        let b = try readBackup(Data(android.utf8))
        #expect(b.meds[0].schedule.anchors == [.routine(.breakfast, offsetMin: -15, amount: 14), .routine(.lunch, offsetMin: -15, amount: 8), .time("23:00", amount: 2)])
        #expect(b.meds[1].schedule == .prn(minGapH: 6, maxPerDay: 4))
        #expect(b.routines?[0].weekend == "09:30")
        let out = try exportBackup(Book(meds: b.meds, logs: b.logs), b.routines ?? [])
        let text = String(decoding: out, as: UTF8.self)
        #expect(!text.contains("null"))
        #expect(text.contains("\"kind\" : \"daily\""))
        let again = try readBackup(out)
        #expect(again.meds == b.meds)
        #expect(again.logs == b.logs)
    }

    @Test func `rejects other files`() {
        #expect(throws: NotABackup.self) { try readBackup(Data(#"{"app":"other","version":1,"exported":"","meds":[],"logs":[]}"#.utf8)) }
    }

    @Test func `calendar export has an alarm per group`() throws {
        let b = try readBackup(Data(android.utf8))
        let ics = buildIcs([b.meds[0]], b.routines!, days: 2, now: local(2026, 10, 19, 0))
        #expect(ics.components(separatedBy: "BEGIN:VEVENT").count == 7)
        #expect(ics.contains("TRIGGER:PT0M"))
    }

    @Test @MainActor func `the store keeps what it was given`() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = Store(file: url)
        store.update { $0.meds = [metformin]; $0.settings.hideNames = true }
        let again = Store(file: url)
        #expect(again.meds == [metformin])
        #expect(again.settings.hideNames)
    }
}
