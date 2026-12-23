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

/// The status bar, the tab bar and sheets take the light of the tab in front: a white clock after Maghrib. The
/// lock was once left to the system, so at night its tab bar kept the day's deep amber on a dark pill, about 2:1
/// (owner, 21 Dec 2026: "serious accessibility issues").
///
/// A view of its own, showing nothing: read in the root, the mushaf's theme and the minute ran the root again,
/// and with it every tab.
struct WindowLight: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    let tab: AppTab

    var body: some View {
        let style = model.light(of: tab)
        let dark = style == .dark || (style == .unspecified && colorScheme == .dark)
        Color.clear
            .onChange(of: style, initial: true) { _, style in Self.set(style) }
            .onChange(of: dark, initial: true) { _, dark in
                if BarLight.shared.dark != dark { BarLight.shared.dark = dark }
            }
            .onDisappear { Self.set(.unspecified) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private static func set(_ style: UIUserInterfaceStyle) {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows where window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
        }
    }
}

/// Whether the tab bar is dark, for its pictures (`TabLabel`) and nothing else.
@MainActor
@Observable
final class BarLight {
    static let shared = BarLight()
    var dark = false
}

/// A tab keeps its own light whatever the window around it takes from the tab in front. Without it a new theme
/// in the mushaf redrew Home as well, hidden behind it, every word measured again and three times over: most of
/// the freeze the owner felt ("changing the theme causes very high drop frames"; seen in a profile, 24 Dec 2026).
struct KeepsItsLight: ViewModifier {
    @Environment(AppModel.self) private var model
    let tab: AppTab

    func body(content: Content) -> some View {
        content.background { LightKeeper(style: model.light(of: tab)).allowsHitTesting(false).accessibilityHidden(true) }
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
