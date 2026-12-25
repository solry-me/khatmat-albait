import SwiftUI
import UIKit

extension UIApplication {
    var windowScenes: [UIWindowScene] { connectedScenes.compactMap { $0 as? UIWindowScene } }
}

extension AppModel {
    /// Whether a tab is dark: the hour's sky on Today, the lock and in the house (each turns to the night theme after
    /// Maghrib), the mushaf's own page. Decided by settings, the hour and the phone (`phoneIsDark`), never by how the
    /// screen looks at the moment: the paper mushaf made the whole window light, so Home behind it turned to day, and
    /// coming back to it at night showed the midday house for a second (owner's recording, 25 Dec 2026).
    func isDark(_ tab: AppTab) -> Bool {
        switch tab {
        case .today, .circle: return skyPhase.isDark
        #if LOCK
        case .lock: return skyPhase.isDark
        #endif
        case .mushaf: return isMushafNight
        }
    }

    /// Whether the mushaf shows its night page.
    var isMushafNight: Bool { look.theme == .night || look.theme == .auto && phoneIsDark }
}

/// The status bar, the tab bar, sheets and menus take the light of the tab in front: a white clock after Maghrib.
/// The lock was once left to the system, so at night its tab bar kept the day's deep amber on a dark pill, about
/// 2:1 (owner, 21 Dec 2026: "serious accessibility issues"). The tabs themselves keep their own (`KeepsItsLight`).
///
/// A view of its own, showing nothing: read in the root, the mushaf's theme and the minute ran the root again,
/// and with it every tab.
struct WindowLight: View {
    @Environment(AppModel.self) private var model
    let tab: AppTab

    var body: some View {
        let dark = model.isDark(tab)
        Color.clear
            .onChange(of: dark, initial: true) { _, dark in
                Self.turnWindows(dark ? .dark : .light)
                if BarLight.shared.dark != dark { BarLight.shared.dark = dark }
            }
            .onDisappear { Self.turnWindows(.unspecified) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    static func turnWindows(_ style: UIUserInterfaceStyle) {
        for window in UIApplication.shared.windowScenes.flatMap(\.windows)
        where window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
    }
}

/// Whether the tab bar is dark, for its pictures (`TabLabel`) and nothing else.
@MainActor
@Observable
final class BarLight {
    static let shared = BarLight()
    var dark = false
}

/// A change of light seen as one: the screen as it was lies over the new one and fades from it.
///
/// Turning everything takes three or four frames, and it doesn't turn together: the page, then the bar, then the glass,
/// each in its own time, from white to black in one step (owner, 24 Dec 2026: "changing the theme causes very high drop
/// frames"; 25 Dec: "so buggy and hard on the eyes make it smoother"). Under a still picture none of it is seen.
@MainActor
enum Dissolve {
    static func over(_ change: () -> Void) {
        guard let window = UIApplication.shared.windowScenes.first(where: { $0.activationState == .foregroundActive })?.keyWindow,
              let picture = window.snapshotView(afterScreenUpdates: false) else { return change() }
        picture.isUserInteractionEnabled = false
        picture.accessibilityElementsHidden = true
        window.addSubview(picture)      // over the open sheet too
        change()
        // A moment first, for what is under it to have turned.
        UIView.animate(withDuration: 0.55, delay: 0.1, options: [.curveEaseInOut, .allowUserInteraction]) {
            picture.alpha = 0
        } completion: { _ in picture.removeFromSuperview() }
    }
}

/// A tab keeps its own light, whatever the window has for the one in front.
struct KeepsItsLight: ViewModifier {
    let tab: AppTab
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.background {
            LightKeeper(style: model.isDark(tab) ? .dark : .light).allowsHitTesting(false).accessibilityHidden(true)
        }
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

/// Tells the model whether the phone itself is dark. Asked of the window's scene, which no page's own light changes.
struct PhoneLight: UIViewRepresentable {
    @Environment(AppModel.self) private var model

    func makeUIView(context: Context) -> Watcher {
        let model = model
        return Watcher { dark in
            if model.phoneIsDark != dark { Dissolve.over { model.phoneIsDark = dark } }
        }
    }
    func updateUIView(_ view: Watcher, context: Context) {}

    final class Watcher: UIView {
        private let tell: (Bool) -> Void
        private weak var scene: UIWindowScene?

        init(tell: @escaping (Bool) -> Void) {
            self.tell = tell
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let scene = window?.windowScene, scene !== self.scene else { return }
            self.scene = scene
            scene.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { [weak self] (scene: UIWindowScene, _: UITraitCollection) in
                self?.read(scene)
            }
            read(scene)
        }

        private func read(_ scene: UIWindowScene) {
            // Not in the middle of drawing the screen that asked.
            let dark = scene.traitCollection.userInterfaceStyle == .dark
            DispatchQueue.main.async { [weak self] in self?.tell(dark) }
        }
    }
}
