import Foundation
import UserNotifications

enum Notifier {
    static let dose = "DOSE", refillKind = "REFILL", travelKind = "TRAVEL"
    static let take = "TAKE", snooze = "SNOOZE", skip = "SKIP", refilled = "REFILLED", later = "LATER", keepHome = "HOME", useLocal = "LOCAL"
    private static let limit = 56
    private static let horizon = 21
    private static var center: UNUserNotificationCenter { .current() }

    static func register() {
        func action(_ id: String, _ title: String, _ icon: String, _ options: UNNotificationActionOptions = []) -> UNNotificationAction {
            UNNotificationAction(identifier: id, title: title, options: options, icon: UNNotificationActionIcon(systemImageName: icon))
        }
        func category(_ id: String, _ actions: [UNNotificationAction], hidden: String) -> UNNotificationCategory {
            UNNotificationCategory(identifier: id, actions: actions, intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: hidden, options: .customDismissAction)
        }
        center.setNotificationCategories([
            category(dose, [action(take, "Taken", "checkmark"), action(snooze, "Snooze 10 min", "clock"), action(skip, "Skip", "forward")], hidden: "Time for your medicines"),
            category(refillKind, [action(refilled, "Refilled", "plus"), action(later, "Later", "clock")], hidden: "A medicine is running low"),
            category(travelKind, [action(keepHome, "Keep home time", "house"), action(useLocal, "Use local", "location")], hidden: "New time zone"),
        ])
    }

    static func allowed() async -> UNAuthorizationStatus { await center.notificationSettings().authorizationStatus }

    static func ask() async -> Bool { (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false }

    static func requests(_ s: Stored, now: Date = Clock.now()) -> [UNNotificationRequest] {
        let away = Clock.keepingHome
        let all = armable(reminders(s.meds, s.settings.routines, s.logs, now, away: away, days: horizon), after: now, limit: limit)
        var out = all.map { r in
            let c = UNMutableNotificationContent()
            c.title = s.settings.hideNames ? "Tend" : r.title
            c.body = s.settings.hideNames ? r.publicBody : r.body
            c.sound = .default
            c.categoryIdentifier = dose
            c.threadIdentifier = r.key
            c.userInfo = ["key": r.key]
            return request(r.id, c, at: r.at, now: now)
        }
        if s.settings.refillAlerts {
            for i in 0..<2 {
                let day = addDays(dayKey(now), i)
                let at = dueDate("\(day)T09:00")
                guard at > now else { continue }
                for med in s.meds.active {
                    guard let info = stockInfo(med, s.settings.routines, day), info.low, let days = info.days else { continue }
                    let c = UNMutableNotificationContent()
                    c.title = s.settings.hideNames ? "Tend" : "\(med.name) is running low"
                    c.body = s.settings.hideNames ? "A medicine is running low" : "\(fmtNum(info.count)) left, about \(plural(days, "day")) at this pace."
                    c.sound = .default
                    c.categoryIdentifier = refillKind
                    c.threadIdentifier = "refill"
                    c.userInfo = ["med": med.id]
                    if out.count < 62 { out.append(request("refill-\(med.id)-\(day)", c, at: at, now: now)) }
                }
                break
            }
        }
        if all.count == limit, let last = all.last {
            let c = UNMutableNotificationContent()
            c.title = "Open Tend to keep reminders going"
            c.body = "iPhone holds a set number at a time. Opening Tend lines up the next ones."
            c.sound = .default
            out.append(request("rearm", c, at: last.at.addingTimeInterval(60), now: now))
        }
        return out
    }

    private static func request(_ id: String, _ c: UNNotificationContent, at: Date, now: Date) -> UNNotificationRequest {
        UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, at.timeIntervalSince(now)), repeats: false))
    }

    static func replan(_ s: Stored) {
        let next = requests(s)
        let ids = Set(next.map(\.identifier))
        let now = Clock.now()
        let nk = nowKey(now)
        center.getPendingNotificationRequests { pending in
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { !ids.contains($0) && $0 != "travel" })
            next.forEach { center.add($0) }
        }
        center.getDeliveredNotifications { delivered in
            let done = delivered.filter { n in
                let info = n.request.content.userInfo
                if let key = info["key"] as? String {
                    guard let slot = findSlot(s.meds, s.settings.routines, s.logs, key, now) else { return true }
                    return slot.state == .snoozed || !slot.doses.contains { doseState(s.logs, $0, nk).pending }
                }
                if let id = info["med"] as? String {
                    return s.meds.find(id).flatMap { stockInfo($0, s.settings.routines, dueDay(nk)) }?.low != true
                }
                return false
            }
            center.removeDeliveredNotifications(withIdentifiers: done.map(\.request.identifier))
        }
    }

    static func travel(_ s: Stored) {
        let t = s.settings.travel
        let here = Clock.deviceZone()
        guard !t.keepHome, t.home != here.identifier, t.seen != here.identifier, let home = TimeZone(identifier: t.home) else { return }
        let c = UNMutableNotificationContent()
        c.title = "You’re on \(zoneName(here.identifier)) time"
        c.body = "\(zoneName(t.home)) is \(gapText(zoneGap(home, here))) \(zoneName(here.identifier)). Keep your doses on \(zoneName(t.home)) time, or follow the clock here?"
        c.sound = .default
        c.categoryIdentifier = travelKind
        c.userInfo = ["zone": here.identifier]
        center.add(UNNotificationRequest(identifier: "travel", content: c, trigger: nil))
    }
}
