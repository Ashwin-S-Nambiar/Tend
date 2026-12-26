import AppIntents

struct TakeDoseIntent: AppIntent {
    static let title: LocalizedStringResource = "Take a dose"
    static let isDiscoverable = false

    @Parameter(title: "Dose") var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor func perform() async throws -> some IntentResult {
        let store = Store.shared
        store.reload()
        if let slot = store.slot(key) { store.apply(take(store.state.book, store.open(slot), slot.label)) }
        return .result()
    }
}

struct SnoozeDoseIntent: AppIntent {
    static let title: LocalizedStringResource = "Snooze a dose"
    static let isDiscoverable = false

    @Parameter(title: "Dose") var key: String

    init() {}
    init(key: String) { self.key = key }

    @MainActor func perform() async throws -> some IntentResult {
        let store = Store.shared
        store.reload()
        if let slot = store.slot(key), slot.state != .done { store.apply(snooze(store.state.book, slot.group, minutes: 10)) }
        return .result()
    }
}
