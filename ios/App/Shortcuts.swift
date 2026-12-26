import AppIntents

struct LogNextIntent: AppIntent {
    static let title: LocalizedStringResource = "Log my next dose"
    static let description = IntentDescription("Marks the dose that is due as taken.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = Store.shared
        store.reload()
        guard let slot = store.slot("next") else { return .result(dialog: "Nothing is scheduled.") }
        guard slot.isDue else { return .result(dialog: "Nothing is due. Next is \(slot.label.lowercased()) at \(fmtTime(slot.key)).") }
        let done = take(store.state.book, store.open(slot), slot.label)
        store.apply(done)
        Router.shared.tick()
        return .result(dialog: "\(done?.message ?? "Already logged").")
    }
}

struct TendShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogNextIntent(), phrases: ["Log my dose in \(.applicationName)", "Log my next dose in \(.applicationName)"], shortTitle: "Log a dose", systemImageName: "checkmark.circle")
    }
}
