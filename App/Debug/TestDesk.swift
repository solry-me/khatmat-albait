#if DEBUG || TEST_COPY
import SwiftUI
import UIKit
import WirdCore

/// Every page and every kind of day, to open by hand: setup, the lock, the last ten nights, Eid, a family. Each has
/// made-up people and a record of its own, so nothing of the owner's own reading changes, and none of it reaches the
/// server or the reminders. Only in the copy for the owner's phone (its row stands first in the settings); in Debug so
/// that the robot finger can try it ("settings-desk"). The App Store's build holds none of it.
@MainActor
@Observable
final class TestDesk {
    static let shared = TestDesk()
    /// The page being tried, as `ScreenshotMode` knows it.
    nonisolated(unsafe) private(set) static var screen: String?

    static var isOffered: Bool {
        #if TEST_COPY
        return screen == nil
        #else
        return ScreenshotMode.screen == "settings-desk"
        #endif
    }

    struct Stop: Identifiable {
        let name: String, screen: String
        var id: String { screen }
    }
    static let stops: [(title: String, stops: [Stop])] = [
        ("Start", [Stop(name: "Setup, from the first page", screen: "onboarding-welcome")]),
        ("The lock (acted: Apple hasn't allowed the real one yet)", [
            Stop(name: "The lock, on", screen: "lock"), Stop(name: "The lock, off", screen: "lock-off"),
            Stop(name: "The lock at a prayer", screen: "lock-prayer"), Stop(name: "The lock, without Plus", screen: "lock-free"),
        ]),
        ("Reading", [
            Stop(name: "The day's last page, page by page", screen: "reader-pages-last"),
            Stop(name: "The day's last page, verse by verse", screen: "reader-last"),
            Stop(name: "A sura finished", screen: "reader-suradone"),
            Stop(name: "A khatmah finished", screen: "completion-khatmah"),
        ]),
        ("Home through the day", [
            Stop(name: "Before Ramadan", screen: "preramadan"), Stop(name: "Dawn", screen: "home-dawn"),
            Stop(name: "Morning", screen: "home-day"), Stop(name: "Sunset", screen: "home-sunset"),
            Stop(name: "Night", screen: "home-night"), Stop(name: "Today's reading done", screen: "home-done"),
            Stop(name: "A few days missed", screen: "home-behind"), Stop(name: "A streak lost", screen: "home-lost"),
        ]),
        ("Prayer", [
            Stop(name: "The pause", screen: "pause"), Stop(name: "The pause is over", screen: "pause-done"),
        ]),
        ("The last ten nights and Eid", [
            Stop(name: "Home in the last ten", screen: "home-lastten"), Stop(name: "The 27th night", screen: "lastten-late"),
            Stop(name: "Eid", screen: "eid"), Stop(name: "Shawwal's fasts", screen: "shawwal-more"),
        ]),
        ("Family", [
            Stop(name: "No house yet", screen: "circle-empty"), Stop(name: "A house of one", screen: "circle-alone"),
            Stop(name: "A family of five", screen: "circle"), Stop(name: "A family of nine", screen: "circle-big"),
            Stop(name: "Their khatmah finished", screen: "circle-finished"),
        ]),
        ("Plus", [Stop(name: "The page about Plus", screen: "paywall"), Stop(name: "The year, with Plus", screen: "year-plus")]),
        ("As the App Store gets it, without the lock", [Stop(name: "Home", screen: "home+ship")]),
    ]

    /// The made-up record on show, or nil: the owner's own.
    private(set) var model: AppModel?
    /// Another record is another app: everything starts again with it, once the one before has gone (going, it gives the
    /// clock back its own light, over the new one's).
    private(set) var turn = 0
    private(set) var changing = false
    var listed = false
    @ObservationIgnored private var tab: UIWindow?

    func open(_ stop: Stop) { change(to: stop.screen) }
    /// Back to one's own app, with the list open for the next.
    func close() { change(to: nil) }

    private func change(to screen: String?) {
        listed = false
        // Whatever is open belongs to the record that goes.
        let root = Self.scene?.keyWindow?.rootViewController
        guard let root, root.presentedViewController != nil else { return set(screen) }
        root.dismiss(animated: true) { self.set(screen) }
    }

    private func set(_ screen: String?) {
        changing = true
        tab = nil
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            Self.screen = screen
            model = screen.map { AppModel(storage: .scratch, demo: .make(for: ScreenshotMode.screen ?? $0)) }
            // Its page stands there at once, not after a moment of the Home under it.
            if let screen, screen.hasPrefix("completion-khatmah") { model?.khatmahJustDone = true }
            turn += 1
            changing = false
            guard screen == nil else { return showTab() }
            try? await Task.sleep(for: .milliseconds(400))
            listed = true
        }
    }

    private static var scene: UIWindowScene? { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }

    /// The way back: a small black tab at the screen's edge, in a window of its own, so that it stands over sheets too
    /// and is plainly no part of the page.
    private func showTab() {
        guard tab == nil, let scene = Self.scene else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        let host = UIHostingController(rootView: BackTab())
        host.view.backgroundColor = .clear
        host.safeAreaRegions = []
        window.rootViewController = host
        window.frame = CGRect(x: 0, y: scene.screen.bounds.height * 0.56, width: 44, height: 64)
        window.isHidden = false
        tab = window
    }
}

private struct BackTab: View {
    var body: some View {
        Button { TestDesk.shared.close() } label: {
            Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                .frame(width: 34, height: 52)
                .background(.black, in: UnevenRoundedRectangle(bottomTrailingRadius: 17, topTrailingRadius: 17, style: .continuous))
                .frame(width: 44, height: 64, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel("Back to my own app")
    }
}

struct TestDeskRow: View {
    @State private var open = false

    var body: some View {
        GroupCard {
            Button { open = true } label: {
                ListRow(symbol: "square.stack.3d.up.fill", title: "Try every screen",
                        subtitle: "Only in this test copy. Your own reading stays as it is.") { Chevron() }
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $open) { TestDeskList() }
    }
}

struct TestDeskList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            // Bought here it costs nothing and stays: this takes it away again, to see the app both ways.
            Toggle("Plus in my own app", isOn: Bindable(model).settings.cantAffordGranted)
            ForEach(TestDesk.stops, id: \.title) { group in
                Section(group.title) {
                    ForEach(group.stops) { stop in
                        Button(stop.name) { TestDesk.shared.open(stop) }.foregroundStyle(Palette.ink)
                    }
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .presentationDetents([.large])
    }
}
#endif
