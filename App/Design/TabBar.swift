import SwiftUI

// The tab bar is Apple's own (design/GLASS.md): on iOS 26 it floats on Liquid Glass over each
// screen's picture, shrinks while a long page scrolls, and the selected tab lights up in the
// app's tint. The old paper tray (a hard-edged sticker with a saffron pill) is gone with the
// sticker look.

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

    /// SF Symbols; the tab bar fills the selected one.
    var symbol: String {
        switch self {
        case .today: return "house"
        case .mushaf: return "book.closed"
        case .circle: return "person.2"
        case .lock: return "lock"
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

    /// A short sheet over the screen (the reader's settings): Apple's Liquid Glass sheet on iOS 26,
    /// inset from the edges with the page showing around it; a card face before it.
    @ViewBuilder
    func glassSheet() -> some View {
        if #available(iOS 26.0, *) {
            self.presentationDragIndicator(.visible)
        } else {
            self.presentationBackground(Palette.card).presentationCornerRadius(30).presentationDragIndicator(.visible)
        }
    }
}
