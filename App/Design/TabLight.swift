import SwiftUI
import UIKit

extension AppModel {
    /// The light of a tab: the hour's on Today, the lock and in the house (each turns to the night theme after
    /// Maghrib), the mushaf's own page theme. Only settings and the hour decide it, never the current
    /// appearance, so it can't feed back on itself; `unspecified` leaves it to the phone.
    func light(of tab: AppTab) -> UIUserInterfaceStyle {
        switch tab {
        case .today, .circle, .lock:
            guard let phase = timedSkyPhase else { return .unspecified }
            return phase.isDark ? .dark : .light
        case .mushaf:
            switch look.theme {
            case .night: return .dark
            case .paper: return .light
            case .auto: return .unspecified
            }
        }
    }
}

/// The status bar, the tab bar, sheets and menus take the light of the tab in front: a white clock after Maghrib.
/// The lock was once left to the system, so at night its tab bar kept the day's deep amber on a dark pill, about
/// 2:1 (owner, 21 Dec 2026: "serious accessibility issues").
///
/// Turning the window makes SwiftUI go through everything in it again, about 45 ms on an M4: three or four frames
/// lost in the middle of the switch's own movement (owner, 24 Dec 2026: "changing the theme causes very high drop
/// frames"). So when the mushaf's theme changes, what is in sight turns at once, each by itself (the page, the tab
/// bar, the sheet it is chosen in: 10 ms, no frame lost), and the window follows when nothing moves any more.
/// (Measured side by side; Home hidden behind the mushaf, the first suspect, made no difference.)
///
/// A view of its own, showing nothing: read in the root, the mushaf's theme and the minute ran the root again,
/// and with it every tab.
struct WindowLight: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    let tab: AppTab
    /// The tab the window was last turned for.
    @State private var turnedFor: AppTab?
    @State private var following: Task<Void, Never>?

    var body: some View {
        let style = model.light(of: tab)
        let dark = style == .dark || (style == .unspecified && colorScheme == .dark)
        Color.clear
            .onChange(of: style, initial: true) { _, style in
                following?.cancel()
                Self.turnWhatShows(style)
                // Another tab, or the first look: at once, or its clock would be white on paper for a moment.
                guard turnedFor == tab else { return Self.turnWindows(style) }
                following = Task {
                    try? await Task.sleep(for: .seconds(0.6))
                    if !Task.isCancelled, ScreenshotMode.screen?.hasSuffix("-held") != true { Self.turnWindows(style) }
                }
            }
            .onChange(of: tab, initial: true) { _, tab in turnedFor = tab }
            .onChange(of: dark, initial: true) { _, dark in
                if BarLight.shared.dark != dark { BarLight.shared.dark = dark }
            }
            .onDisappear {
                following?.cancel()
                Self.turnWhatShows(.unspecified)
                Self.turnWindows(.unspecified)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private static var windows: [UIWindow] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
    }

    /// The tab bar and an open sheet. The page has its own light (`KeepsItsLight`).
    private static func turnWhatShows(_ style: UIUserInterfaceStyle) {
        for window in windows {
            guard let root = window.rootViewController else { continue }
            if let bar = tabs(in: root)?.tabBar, bar.overrideUserInterfaceStyle != style { bar.overrideUserInterfaceStyle = style }
            var sheet = root.presentedViewController
            while let open = sheet {
                if open.overrideUserInterfaceStyle != style { open.overrideUserInterfaceStyle = style }
                sheet = open.presentedViewController
            }
        }
    }

    private static func turnWindows(_ style: UIUserInterfaceStyle) {
        for window in windows where window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
    }

    private static func tabs(in controller: UIViewController) -> UITabBarController? {
        (controller as? UITabBarController) ?? controller.children.lazy.compactMap { tabs(in: $0) }.first
    }
}

/// Whether the tab bar is dark, for its pictures (`TabLabel`) and nothing else.
@MainActor
@Observable
final class BarLight {
    static let shared = BarLight()
    var dark = false
}

/// The mushaf keeps the light of its own page, before the window follows (`WindowLight`).
struct KeepsItsLight: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.background { LightKeeper(style: model.light(of: .mushaf)).allowsHitTesting(false).accessibilityHidden(true) }
    }
}

/// Sets the light on the tab's own view controller, which it finds as its parent.
private struct LightKeeper: UIViewControllerRepresentable {
    let style: UIUserInterfaceStyle

    func makeUIViewController(context: Context) -> Keeper { Keeper() }
    func updateUIViewController(_ keeper: Keeper, context: Context) {
        keeper.style = style
        keeper.keep()
    }

    final class Keeper: UIViewController {
        var style = UIUserInterfaceStyle.unspecified

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            keep()
        }

        func keep() {
            // Only a tab's own controller, never the one that holds the tabs.
            guard let tab = parent, tab.tabBarController != nil, tab.overrideUserInterfaceStyle != style else { return }
            tab.overrideUserInterfaceStyle = style
        }
    }
}
