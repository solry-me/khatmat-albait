import SwiftUI

// The tab bar is Apple's own (design/GLASS.md): on iOS 26 it floats on Liquid Glass over each
// screen's picture and shrinks while a long page scrolls. The tab you're on is the bright one, at
// full strength on the glass pill, and the others step back; no colour (owner, 23 Dec 2026, of
// Revolut's: "it looks much better when you dont use the primary color for the selected tab instead
// use brightness").

enum AppTab: Hashable, CaseIterable, Identifiable {
    case today, mushaf, circle, lock
    var id: Self { self }

    var title: String {
        switch self {
        case .today: return Copy.Home.tab
        case .mushaf: return Copy.Reader.tab
        case .circle: return Copy.Circle.tab
        case .lock: return Copy.Lock.tab
        }
    }

    var symbol: String {
        switch self {
        case .today: return "house.fill"
        case .mushaf: return "book.closed.fill"
        case .circle: return "person.2.fill"
        case .lock: return "lock.fill"
        }
    }
}

/// A tab's icon and name. iOS 26 draws every tab that isn't selected at full strength whatever it is
/// asked (its glass ignores `unselectedItemTintColor` and a bar appearance), so the icon carries its
/// own brightness.
struct TabLabel: View {
    let tab: AppTab
    let selected: Bool
    let dark: Bool

    var body: some View {
        Label {
            Text(tab.title)
        } icon: {
            if let symbol = UIImage(systemName: tab.symbol, withConfiguration: UIImage.SymbolConfiguration(textStyle: .body, scale: .large)) {
                Image(uiImage: symbol.withTintColor(TabTone.color(selected: selected, dark: dark), renderingMode: .alwaysOriginal))
            }
        }
    }
}

enum TabTone {
    /// Ivory over grey at night, ink over grey by day; the quiet ones still read (5.7:1 and 5:1).
    static func color(selected: Bool, dark: Bool) -> UIColor {
        switch (selected, dark) {
        case (true, true): return UIColor(hex: 0xFFFAF1)
        case (true, false): return UIColor(hex: 0x141414)
        case (false, true): return UIColor(hex: 0x9D948A)
        case (false, false): return UIColor(hex: 0x6F6860)
        }
    }

    /// The names under the icons, set before the first bar is made.
    static func applyTitles() {
        let item = UITabBarItem.appearance()
        for (state, selected) in [(UIControl.State.normal, false), (.selected, true)] {
            item.setTitleTextAttributes([.foregroundColor: UIColor { color(selected: selected, dark: $0.userInterfaceStyle == .dark) }], for: state)
        }
    }
}

/// A small round glass button in a screen's corner (the reader's text size).
struct RoundStepButton: View {
    let symbol: String
    let label: String
    var action: () -> Void

    var body: some View {
        GlassIconButton(symbol: symbol, label: label, size: 44, action: action)
    }
}

// MARK: Sheets

extension View {
    /// Every sheet: the handle at the top, and it closes by swiping down; there's no ✕ (owner,
    /// 16 Dec 2026). Its face is the plain page with opaque cards, even over a painted screen (a
    /// sheet with a painting, the paywall, brings its own sky); a sheet that's always at night
    /// passes its colour (Last Ten). On iOS 26 the corners are the system's, concentric with the
    /// screen.
    @ViewBuilder
    func paperSheet(_ color: Color? = nil) -> some View {
        let sheet = Group {
            if let color { self.presentationBackground(color) } else { self.presentationBackground { PlainPage() } }
        }
        .environment(\.skySurface, false)
        if #available(iOS 26.0, *) {
            sheet.presentationDragIndicator(.visible)
        } else {
            sheet.presentationCornerRadius(30).presentationDragIndicator(.visible)
        }
    }
}
