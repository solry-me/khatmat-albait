import SwiftUI

// The tab bar is Apple's own (design/GLASS.md): on iOS 26 it floats on Liquid Glass over each screen's picture. The tab
// you're on is the bright one, at full strength on the glass pill, and the others step back; no colour.

enum AppTab: Hashable, CaseIterable, Identifiable {
    case today, mushaf, circle
    #if LOCK      // App/Lock/AppLock.swift
    case lock
    #endif
    var id: Self { self }

    var title: String {
        switch self {
        case .today: return Copy.Home.tab
        case .mushaf: return Copy.Reader.tab
        case .circle: return Copy.Circle.tab
        #if LOCK
        case .lock: return Copy.Lock.tab
        #endif
        }
    }

    var symbol: String {
        switch self {
        case .today: return "house.fill"
        case .mushaf: return "book.closed.fill"
        case .circle: return "person.2.fill"
        #if LOCK
        case .lock: return "lock.fill"
        #endif
        }
    }
}

/// A tab's icon and name, drawn as one picture that carries its own brightness. iOS 26 draws every
/// name at full strength whatever it is asked (`unselectedItemTintColor`, a bar appearance and title
/// attributes are all ignored; tried on 26.2), so a name set as text stayed as bright as the tab
/// you're on. VoiceOver reads the tab's title.
struct TabLabel: View {
    let tab: AppTab
    let selected: Bool

    var body: some View {
        Image(uiImage: TabPicture.image(tab, selected: selected, dark: BarLight.shared.dark))
            .accessibilityLabel(tab.title)
    }
}

@MainActor
private enum TabPicture {
    private static var made: [String: UIImage] = [:]

    static func image(_ tab: AppTab, selected: Bool, dark: Bool) -> UIImage {
        let bold = UIAccessibility.isBoldTextEnabled
        let key = "\(tab) \(selected) \(dark) \(bold)"
        if let image = made[key] { return image }
        let color = color(selected: selected, dark: dark)
        let icon = UIImage(systemName: tab.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium))?
            .withTintColor(color, renderingMode: .alwaysOriginal)
        // The bar's own size for names, in the app's face.
        let font = UIFont(name: bold ? "IBMPlexSansArabic-Bold" : "IBMPlexSansArabic-Medium", size: 10.5) ?? .systemFont(ofSize: 10.5, weight: .medium)
        let name = NSAttributedString(string: tab.title, attributes: [.font: font, .foregroundColor: color])
        let words = name.size(), box: CGFloat = 25
        let size = CGSize(width: ceil(max(words.width, 34)), height: box + ceil(words.height))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            if let icon {
                icon.draw(at: CGPoint(x: (size.width - icon.size.width) / 2, y: (box - icon.size.height) / 2))
            }
            name.draw(at: CGPoint(x: (size.width - words.width) / 2, y: box))
        }.withRenderingMode(.alwaysOriginal)
        image.accessibilityLabel = tab.title
        made[key] = image
        return image
    }

    /// Ivory over grey at night, ink over grey by day; the quiet ones still read (5.7:1 and 5:1).
    private static func color(selected: Bool, dark: Bool) -> UIColor {
        switch (selected, dark) {
        case (true, true): return UIColor(hex: 0xFFFAF1)
        case (true, false): return UIColor(hex: 0x141414)
        case (false, true): return UIColor(hex: 0x9D948A)
        case (false, false): return UIColor(hex: 0x6F6860)
        }
    }
}

// MARK: Sheets

extension View {
    /// Every sheet: the handle at the top, and it closes by swiping down; there's no ✕. Its face is the plain page with
    /// opaque cards, even over a painted screen (a sheet with a painting, the paywall, brings its own sky); a sheet
    /// that's always at night passes its colour (Last Ten). On iOS 26 the corners are the system's, concentric with the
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

extension ScreenHeader {
    /// The title at the top of a sheet: as far from its edge, and from what comes under it, on every one. `gap`: the
    /// room the sheet leaves between its own pieces, which stands under the title already.
    func onSheet(over gap: CGFloat) -> some View {
        padding(.top, Metrics.sheetTop).padding(.bottom, Metrics.underTitle - gap)
    }
}

extension View {
    /// All that a sheet holds: the page's margins, and the same room under the last of it.
    func sheetMargins() -> some View { padding(.horizontal, Metrics.gutter).padding(.bottom, Metrics.sheetFoot) }
}

/// A sheet as tall as what it says, no taller: an empty half reads as unfinished. What doesn't fit the screen scrolls.
///
/// It takes the whole sheet, the home indicator's strip as well: since iOS 27 a sheet asked for a height is that tall
/// with the strip in it (before, the strip came on top). Without that, everything is 25 pt too tall for its own sheet,
/// and a finger slides the title up under the handle.
struct FittedSheet<Content: View>: View {
    /// How tall it opens, before it has been laid out; near enough that nobody sees it settle.
    let about: CGFloat
    @ViewBuilder let content: Content
    @State private var height: CGFloat?

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(.container, edges: .bottom)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.height(height ?? about)])
    }
}
