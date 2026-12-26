import Foundation
import Observation
import WidgetKit

enum Theme: String, Codable, CaseIterable { case system, light, dark }

struct Travel: Codable, Hashable {
    var mode = "local"
    var home = ""
    var seen: String?
    var keepHome: Bool { mode == "home" }
}

struct Settings: Codable, Hashable {
    var name = ""
    var routines = Routine.defaults
    var theme = Theme.system
    var sound = true
    var hideNames = false
    var refillAlerts = true
    var onboarded = false
    var travel = Travel()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        name = (try? c.decode(String.self, forKey: .name)) ?? d.name
        routines = (try? c.decode([Routine].self, forKey: .routines)) ?? d.routines
        theme = (try? c.decode(Theme.self, forKey: .theme)) ?? d.theme
        sound = (try? c.decode(Bool.self, forKey: .sound)) ?? d.sound
        hideNames = (try? c.decode(Bool.self, forKey: .hideNames)) ?? d.hideNames
        refillAlerts = (try? c.decode(Bool.self, forKey: .refillAlerts)) ?? d.refillAlerts
        onboarded = (try? c.decode(Bool.self, forKey: .onboarded)) ?? d.onboarded
        travel = (try? c.decode(Travel.self, forKey: .travel)) ?? d.travel
    }

    func routine(_ id: RoutineId) -> Routine {
        routines.first { $0.id == id } ?? Routine.defaults.first { $0.id == id }!
    }

    mutating func set(_ id: RoutineId, _ change: (inout Routine) -> Void) {
        routines = RoutineId.allCases.map { r in
            var x = routine(r)
            if r == id { change(&x) }
            return x
        }
    }
}

struct Stored: Codable, Hashable {
    var meds: [Medicine] = []
    var logs: [DoseLog] = []
    var settings = Settings()
    var book: Book { Book(meds: meds, logs: logs) }
}

@MainActor @Observable
final class Store {
    static let shared = Store()

    private(set) var state = Stored()
    @ObservationIgnored let shared: Bool
    @ObservationIgnored private let file: URL
    @ObservationIgnored private var read: Date?
    @ObservationIgnored private var unreadable = false

    var meds: [Medicine] { state.meds }
    var logs: [DoseLog] { state.logs }
    var routines: [Routine] { state.settings.routines }
    var settings: Settings { state.settings }

    init(file custom: URL? = nil) {
        let group = Self.container()
        shared = group != nil
        file = custom ?? (group ?? .documentsDirectory).appending(path: "tend.json")
        Clock.followDevice()
        reload()
    }

    private static func container() -> URL? {
        let renamed = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        return (renamed + ["group.in.co.ashwin.tend"]).lazy.compactMap {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
        }.first
    }

    private var modified: Date? { try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date }

    func reload() {
        let stamp = modified
        guard read == nil || stamp != read else { return applyZone() }
        if FileManager.default.fileExists(atPath: file.path) {
            guard let data = try? Data(contentsOf: file) else {
                unreadable = true
                return
            }
            do {
                state = try JSONDecoder().decode(Stored.self, from: data)
            } catch {
                try? data.write(to: file.deletingPathExtension().appendingPathExtension("damaged.json"))
            }
        }
        unreadable = false
        read = stamp ?? .distantPast
        if state.settings.travel.home.isEmpty { state.settings.travel.home = Clock.deviceZone().identifier }
        state.meds = state.meds.byCreation
        applyZone()
    }

    func applyZone() {
        let t = state.settings.travel
        Clock.setZone(t.keepHome ? TimeZone(identifier: t.home) : nil)
    }

    func update(_ change: (inout Stored) -> Void) {
        reload()
        if unreadable { return }
        var next = state
        change(&next)
        if next == state { return }
        state = next
        applyZone()
        do {
            try JSONEncoder().encode(next).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            read = modified
        } catch {
            read = nil
        }
        Notifier.replan(next)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func edit(_ change: Edit) {
        update { s in
            let b = change(s.book)
            (s.meds, s.logs) = (b.meds, b.logs)
        }
    }

    func settings(_ change: (inout Settings) -> Void) { update { change(&$0.settings) } }

    @discardableResult
    func apply(_ outcome: Outcome?) -> (() -> Void)? {
        guard let outcome else { return nil }
        update { ($0.meds, $0.logs) = (outcome.book.meds, outcome.book.logs) }
        return { [weak self] in self?.edit(outcome.undo) }
    }

    func today(at now: Date = Clock.now()) -> TodayModel {
        TodayModel(meds: meds, routines: routines, logs: logs, now: now)
    }

    func slot(_ due: String, at now: Date = Clock.now()) -> Slot? { findSlot(meds, routines, logs, due, now) }

    func open(_ slot: Slot, at now: Date = Clock.now()) -> [Dose] {
        slot.doses.filter { doseState(logs, $0, nowKey(now)).pending }
    }
}
