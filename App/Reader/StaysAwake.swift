import SwiftUI

/// Keeps the screen on while someone reads. A page takes about two minutes and many phones lock
/// after thirty seconds, so the mushaf went dark mid-page. It lets go when the reader leaves the
/// screen, and after a quarter of an hour with nothing read or turned, in case the phone was put
/// down open.
struct StaysAwake: ViewModifier {
    /// Changes with every page turned and verse marked.
    let activity: [Int]
    static let patience: Duration = .seconds(15 * 60)

    private struct Key: Equatable {
        let on: Bool
        let activity: [Int]
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var visible = false

    func body(content: Content) -> some View {
        let on = visible && scenePhase == .active && ScreenshotMode.screen == nil
        content
            .onAppear { visible = true }
            .onDisappear {
                visible = false
                UIApplication.shared.isIdleTimerDisabled = false
            }
            .task(id: Key(on: on, activity: activity)) {
                UIApplication.shared.isIdleTimerDisabled = on
                guard on else { return }
                try? await Task.sleep(for: Self.patience)
                if !Task.isCancelled { UIApplication.shared.isIdleTimerDisabled = false }
            }
    }
}
