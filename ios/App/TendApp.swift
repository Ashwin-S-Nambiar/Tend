import BackgroundTasks
import SwiftUI
import UserNotifications

@main
struct TendApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var phase

    init() {
        Style.fonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .onOpenURL { Router.shared.open($0) }
                .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in delegate.zoneChanged() }
        }
        .onChange(of: phase) { _, now in
            switch now {
            case .active: delegate.resumed()
            case .background: Refresh.schedule()
            default: break
            }
        }
        .backgroundTask(.appRefresh(Refresh.id)) {
            await MainActor.run {
                Store.shared.reload()
                Notifier.replan(Store.shared.state)
                Refresh.schedule()
            }
        }
    }
}

enum Refresh {
    static let id = "in.co.ashwin.tend.plan"

    static func schedule() {
        let r = BGAppRefreshTaskRequest(identifier: id)
        r.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 3600)
        try? BGTaskScheduler.shared.submit(r)
    }
}

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private var zone = Clock.deviceZone().identifier
    private var settling: Task<Void, Never>?

    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Task { Notifier.register() }
        return true
    }

    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem { Router.shared.shortcut(item.type) }
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }

    func resumed() {
        NSTimeZone.resetSystemTimeZone()
        Clock.followDevice()
        Store.shared.reload()
        Router.shared.tick()
        zoneChanged()
        settling?.cancel()
        settling = Task {
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { Notifier.replan(Store.shared.state) }
        }
        Task { await Router.shared.readPermission() }
    }

    func zoneChanged() {
        let here = Clock.deviceZone().identifier
        guard here != zone else { return }
        zone = here
        Store.shared.applyZone()
        Router.shared.tick()
        Notifier.replan(Store.shared.state)
        Notifier.travel(Store.shared.state)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let info = r.notification.request.content.userInfo
        let store = Store.shared
        store.reload()
        if let key = info["key"] as? String {
            let slot = store.slot(key)
            switch r.actionIdentifier {
            case Notifier.take: slot.map { _ = store.apply(take(store.state.book, store.open($0), $0.label)) }
            case Notifier.skip: slot.map { _ = store.apply(skip(store.state.book, store.open($0), $0.label)) }
            case Notifier.snooze: slot.map { _ = store.apply(snooze(store.state.book, $0.group, minutes: 10)) }
            case UNNotificationDefaultActionIdentifier: Router.shared.show(.dose(key))
            default: break
            }
        } else if let id = info["med"] as? String {
            if r.actionIdentifier == Notifier.refilled, let med = store.meds.find(id) { store.apply(refill(store.state.book, med)) }
            if r.actionIdentifier == UNNotificationDefaultActionIdentifier { Router.shared.medicine(id) }
        } else if let here = info["zone"] as? String {
            switch r.actionIdentifier {
            case Notifier.keepHome: store.settings { $0.travel.mode = "home"; $0.travel.seen = here }
            case Notifier.useLocal: store.settings { $0.travel.mode = "local"; $0.travel.seen = here }
            default: break
            }
        }
        Router.shared.tick()
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ scene: UIWindowScene, performActionFor item: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        Router.shared.shortcut(item.type)
        completionHandler(true)
    }
}
