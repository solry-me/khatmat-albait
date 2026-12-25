import AppIntents

/// «متابعة القراءة» for Siri, Spotlight and the Shortcuts app: opens the mushaf where you stopped.
struct ContinueReadingIntent: AppIntent {
    static let title: LocalizedStringResource = "متابعة القراءة"
    static let description = IntentDescription("فتح المصحف حيث توقّفت القراءة.")
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        AppDelegate.open?(.reader, nil)
        return .result()
    }
}

struct KhatmahShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ContinueReadingIntent(),
                    phrases: ["متابعة القراءة في \(.applicationName)",
                              "بدء القراءة في \(.applicationName)",
                              "فتح المصحف في \(.applicationName)"],
                    shortTitle: "متابعة القراءة", systemImageName: "book.fill")
    }
}
