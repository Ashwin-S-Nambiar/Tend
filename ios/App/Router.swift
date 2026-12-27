import SwiftUI
import UserNotifications

enum Page: String, CaseIterable, Identifiable {
    case today = "Today", medicines = "Medicines", history = "History", you = "You"
    var id: String { rawValue }

    func icon(_ on: Bool) -> String {
        switch self {
        case .today: on ? "icTodayOn" : "icToday"
        case .medicines: on ? "icMedsOn" : "icMeds"
        case .history: on ? "icHistoryOn" : "icHistory"
        case .you: on ? "icYouOn" : "icYou"
        }
    }
}

enum Panel: Hashable, Identifiable {
    case dose(String), add, edit(String)
    var id: Self { self }
}

enum HistorySpan: String, CaseIterable, Identifiable {
    case week = "Week", month = "Month", quarter = "3 months", dates = "Dates"
    var id: String { rawValue }
}

struct HistoryFilter: Hashable {
    var span = HistorySpan.week
    var back = 0
    var med: String?
    var status: EntryStatus?
    var from: String?
    var to: String?

    func period(_ today: String) -> Period {
        switch span {
        case .week: .last(7, back: back, today: today)
        case .month: .month(back: back, today: today)
        case .quarter: .last(91, back: back, today: today)
        case .dates: Period(from: from ?? addDays(today, -13), to: to ?? today)
        }
    }
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var undo: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

@MainActor @Observable
final class Router {
    static let shared = Router()

    var page = Page.today
    var panel: Panel?
    var medicines: [String] = []
    var history: [String] = []
    var you: [String] = []
    var filter = HistoryFilter()
    var toast: Toast?
    var now = Clock.now()
    var dusk = false
    var sky = false
    var landed = false
    var arrived = false
    var flying: Set<String> = []
    @ObservationIgnored var perches: [String: (rect: CGRect, scene: DayScene)] = [:]
    @ObservationIgnored var hero: (rect: CGRect, scene: DayScene)?
    @ObservationIgnored var track = CGRect.zero
    @ObservationIgnored var stage: (rect: CGRect, mood: Mood)?
    var stageDark = false
    var permission = UNAuthorizationStatus.notDetermined

    var allowed: Bool { [.authorized, .provisional, .ephemeral].contains(permission) }

    func tick() { now = Clock.now() }

    func readPermission() async { permission = await Notifier.allowed() }

    func askPermission() async {
        if permission == .denied {
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { await UIApplication.shared.open(url) }
            return
        }
        _ = await Notifier.ask()
        await readPermission()
        Notifier.replan(Store.shared.state)
    }

    func act(_ outcome: Outcome?) {
        guard let outcome else { return }
        let undo = withAnimation(.smooth(duration: 0.35)) { Store.shared.apply(outcome) }
        tick()
        Feels.play(outcome.feel)
        say(outcome.message, undo: undo)
    }

    func say(_ text: String, undo: (() -> Void)? = nil) {
        withAnimation(.snappy) { toast = Toast(text: text, undo: undo) }
        AccessibilityNotification.Announcement(text).post()
    }

    func show(_ p: Panel) {
        page = p == .add ? page : .today
        panel = p
    }

    func medicine(_ id: String) {
        page = .medicines
        medicines = [id]
    }

    func entries(of id: String) {
        filter = HistoryFilter(span: .month, med: id)
        history = []
        page = .history
    }

    func shortcut(_ type: String) { open(URL(string: "tend://\(type)")!) }

    func open(_ url: URL) {
        #if DEBUG
        if url.host() == "debug" { return Sample.run(url.lastPathComponent) }
        #endif
        guard Store.shared.settings.onboarded else { return }
        let id = url.pathComponents.dropFirst().first
        panel = nil
        switch url.host() {
        case "today": page = .today
        case "dose": show(.dose(id ?? "next"))
        case "medicine": if let id, id != "new" { medicine(id) } else { show(.add) }
        case "medicines": page = .medicines
        case "history": page = .history
        case "you": page = .you
        default: break
        }
    }
}
