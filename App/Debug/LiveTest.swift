#if DEBUG
import UIKit

/// The app itself, with its real files and its real server, for `Tests/Gestures/LiveHouseTests.swift`. Launched with
/// `-live fresh` it starts as on a phone that has just got it, with `-live again` as it was left, and with
/// `-live forget` it deletes its account from the server and says whether that was done, whatever the test before it
/// came to. In all three nothing moves by itself (`ScreenshotMode.still`): the finger waits for an app at rest, and a
/// light that breathes never is. Compiled only for Debug: no build that ships holds any of it.
@MainActor
enum LiveTest {
    nonisolated static var mode: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-live"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    /// Before anything is read. The account goes with the rest: the test before has deleted it from the server.
    static func startFresh() {
        guard mode == "fresh" else { return }
        try? CircleSessionKeychain.delete()
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: support.appendingPathComponent("KhatmatAlBait", isDirectory: true))
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        AppGroup.defaults?.removePersistentDomain(forName: AppGroup.id)
    }

    static func forget(_ model: AppModel) {
        guard mode == "forget" else { return }
        Task {
            let done = await model.circles.deleteMyData()
            let said = UIAlertController(title: done ? "forgotten" : "kept", message: model.circles.lastError, preferredStyle: .alert)
            while true {
                let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
                if var top = window?.rootViewController {
                    while let over = top.presentedViewController { top = over }
                    return top.present(said, animated: false)
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
}
#endif
