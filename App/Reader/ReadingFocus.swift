import SwiftUI
import WirdCore

/// The words alone, as in Books (owner, 24 Dec 2026: "the read focus thing … something like reading on a Books
/// app"): reading on, the card and the tab bar slide away together; scrolling back a little brings both back, and a
/// tap on the page does either. The same in both layouts, and only those two things do it (`ReadingMotion`).
@MainActor
@Observable
final class ReadingFocus {
    /// The words alone.
    private(set) var on = false
    @ObservationIgnored private var motion = ReadingMotion()

    func toggle() { set(!on) }
    func show() { set(false) }

    fileprivate func moved(to y: Double, top: Double, end: Double) {
        if let hide = motion.moved(to: y, top: top, end: end, hidden: on) { set(hide) }
    }
    fileprivate func rested() { motion.rested() }

    private func set(_ hide: Bool) {
        // Whoever goes by VoiceOver or a switch has to find them where they were.
        let hide = hide && !UIAccessibility.isVoiceOverRunning && !UIAccessibility.isSwitchControlRunning
        guard hide != on else { return }
        withAnimation(UIAccessibility.isReduceMotionEnabled ? .easeInOut(duration: 0.2) : .smooth(duration: 0.34)) { on = hide }
    }
}

/// The card over the words. It floats above them, so that going away it uncovers what stood behind it and not a line
/// moves (it stood on top of them in a stack, and everything would have jumped up into its place).
struct ReaderStage<Card: View, Words: View>: View {
    let focus: ReadingFocus
    @ViewBuilder let card: Card
    /// Told how much room the card takes at the top just now.
    @ViewBuilder let words: (_ top: CGFloat) -> Words
    @State private var height: CGFloat = 150
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        words(focus.on ? 0 : height)
            .overlay(alignment: .top) {
                card.scrollIfTooTall()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    // Even a wrapped family notice, in the largest text, must leave room for the verses.
                    .padding(.bottom, 144)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .offset(y: focus.on && !reduceMotion ? -(height + 80) : 0)
                    .opacity(focus.on ? 0 : 1)
                    .allowsHitTesting(!focus.on)
                    .accessibilityHidden(focus.on)
            }
    }
}

extension View {
    /// The mushaf's scroll, under its card and the tab bar: it keeps `top` free at rest, goes out of sight softly at
    /// both ends, and tells the focus how it is read.
    func readsUnder(_ top: CGFloat, focus: ReadingFocus, night: Bool) -> some View {
        modifier(ReadsUnder(top: top, focus: focus, night: night))
    }
}

private struct ReadsUnder: ViewModifier {
    let top: CGFloat
    let focus: ReadingFocus
    let night: Bool

    private struct Place: Equatable {
        var y, top, end: Double
    }

    func body(content: Content) -> some View {
        edges(content.contentMargins(.top, 14, for: .scrollContent))
            .onScrollPhaseChange { _, phase in
                // Moved by hand, or gliding on from it. What the app scrolls itself says nothing about reading.
                reading = phase == .interacting || phase == .decelerating
                if !reading { focus.rested() }
            }
            .onScrollGeometryChange(for: Place.self) { g in
                Place(y: g.contentOffset.y.rounded(), top: -g.contentInsets.top.rounded(),
                      end: (g.contentSize.height + g.contentInsets.bottom - g.containerSize.height).rounded())
            } action: { _, now in
                if reading { focus.moved(to: now.y, top: now.top, end: now.end) }
            }
    }

    @State private var reading = false

    /// iOS 26's own soft edge: the words blur and fade as they go under a bar (owner, 24 Dec 2026: "a blur effect
    /// instead of the shadow"). Before it, they fade into the page.
    @ViewBuilder private func edges(_ content: some View) -> some View {
        if #available(iOS 26.0, *), ScreenshotMode.screen?.contains("-fade") != true {
            content
                .safeAreaBar(edge: .top, spacing: 0) { Color.clear.frame(height: max(1, top)) }
                .scrollEdgeEffectStyle(.soft, for: .vertical)
        } else {
            let page = night ? Palette.night : Palette.plainPage
            content
                .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: max(1, top)) }
                .overlay(alignment: .top) {
                    VStack(spacing: 0) {
                        page.frame(height: max(1, top - 6)).background { page.ignoresSafeArea(edges: .top) }
                        LinearGradient(colors: [page, page.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 24)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                .tabBarScrim(dark: night, hidden: focus.on)
        }
    }
}
