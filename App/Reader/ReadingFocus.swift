import SwiftUI
import WirdCore

/// The words alone, as in Books (owner, 24 Dec 2026: "the read focus thing … something like reading on a Books
/// app"): reading on, the card and the tab bar slide away together; scrolling back a little brings both back, and a
/// tap on the page does either. The same in both layouts. Whenever the app itself takes the reader somewhere (a page
/// turned, the next sura, the same one again) both are there, and they never leave the card's place empty
/// (`ReadingMotion`): owner, 24 Dec 2026, of a black gap over al-Fatiha, "the card and tab should still be shown".
@MainActor
@Observable
final class ReadingFocus {
    /// The words alone.
    private(set) var on = false
    /// The gap between the card and the first line's own.
    static let over: CGFloat = 14
    /// How tall the card is.
    fileprivate(set) var card: CGFloat = 150
    /// How much of the page's foot the tab bar covers when it is there, and what covers it now: 34 pt with the bar away.
    fileprivate(set) var bar: CGFloat = 83
    fileprivate(set) var covered: CGFloat = 83
    /// The screen's height, on which the pages end.
    fileprivate(set) var screen: CGFloat = 874
    /// Goes up when a light is to pass over the card.
    private(set) var light = 0
    /// Words stand where the card is, so it can go without leaving a gap.
    @ObservationIgnored private var filled = false
    @ObservationIgnored private var motion = ReadingMotion()

    func toggle() { if on || filled { set(!on) } }
    func show() { set(false) }

    /// Today's reading is done: the card comes back to say so, a light passes over it, and reading on sends it away
    /// again. (A page of its own stood in the way: owner, 24 Dec 2026, "if someone wants to keep reading let them".)
    func dayDone() {
        let wait = on ? 0.4 : 0.1
        show()
        Task {
            try? await Task.sleep(for: .seconds(wait))
            light += 1
        }
    }

    /// The page stands at `y`, moved there by the reader's hand or not.
    fileprivate func moved(to y: Double, top: Double, end: Double, byHand: Bool) {
        filled = ReadingMotion.filled(at: y, top: top, room: card)
        if byHand {
            if let hide = motion.moved(to: y, top: top, end: end, room: card, hidden: on) { set(hide) }
        } else if on, !filled {
            show()
        }
    }
    fileprivate func rested() { motion.rested() }

    /// Where a page comes to rest at its end. By the screen, on which it ends: what iOS calls visible and what it calls
    /// the bounds both change as the tab bar comes and goes, and neither by as much as the page does.
    nonisolated static func end(_ g: ScrollGeometry, screen: CGFloat) -> CGFloat {
        max(-g.contentInsets.top, g.contentSize.height + g.contentInsets.bottom - screen)
    }

    private func set(_ hide: Bool) {
        let hide = hide && !VoiceOver.orSwitchControl
        guard hide != on else { return }
        withAnimation(UIAccessibility.isReduceMotionEnabled ? .easeInOut(duration: 0.2) : .smooth(duration: 0.34)) { on = hide }
    }
}

/// The light that passes over the card when the day's reading is done, the way its bar filled: right to left, once.
struct PassingLight: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.clear
            .keyframeAnimator(initialValue: 0.0, trigger: reduceMotion ? 0 : trigger) { view, along in
                view.overlay {
                    GeometryReader { geo in
                        let width = geo.size.width
                        LinearGradient(colors: [.clear, Palette.saffronOnTeal.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: width * 0.8)
                            // From just past the right edge to just past the left.
                            .offset(x: width - along * width * 1.8)
                    }
                }
            } keyframes: { _ in
                CubicKeyframe(1.0, duration: 1.3)
            }
            .blendMode(.plusLighter)
            // Its left and right are the screen's.
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The card over the words. It floats above them, so that going away it uncovers what stood behind it and not a line
/// moves (it stood on top of them in a stack, and everything would have jumped up into its place).
struct ReaderStage<Card: View, Words: View>: View {
    let focus: ReadingFocus
    @ViewBuilder let card: Card
    @ViewBuilder let words: Words
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        words.background {
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { now in
                    focus.covered = now
                    if now > focus.bar || !focus.on && now > 40 { focus.bar = now }
                    // Opened straight from a reminder there may be no key window yet.
                    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                    if let scene = scenes.first { focus.screen = (scene.keyWindow ?? scene.windows.first)?.bounds.height ?? scene.screen.bounds.height }
                }
        }
        .overlay(alignment: .top) {
            if !focus.on {
                card.scrollIfTooTall()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { focus.card = $0 }
                    // Even a wrapped family notice, in the largest text, must leave room for the verses.
                    .padding(.bottom, 144)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .transition(reduceMotion ? .opacity : .offset(y: -focus.card - 80).combined(with: .opacity))
            }
        }
    }
}

extension View {
    /// The mushaf's scroll, under its card and the tab bar: it goes out of sight softly at both ends, and tells the
    /// focus how it is read. `inView`: false for a page on its way out, or waiting to come.
    func readsUnder(_ focus: ReadingFocus, night: Bool, inView: Bool = true) -> some View {
        modifier(ReadsUnder(focus: focus, night: night, inView: inView)).softEdges()
    }
}

private struct ReadsUnder: ViewModifier {
    let focus: ReadingFocus
    let night: Bool
    let inView: Bool
    @State private var reading = false
    /// Something has gone under the card. At rest nothing has, and the first line's card stands whole.
    @State private var under = false
    /// The card's room, held while the page is scrolled: a notice from the family makes the card taller, and the line
    /// being read would have jumped down by as much. Back at the top the page makes way for it.
    @State private var held: CGFloat?
    /// Where the page stands, kept for when it comes into view: laid out ahead, it told the focus nothing.
    @State private var stands = Stands()

    private struct Place: Equatable {
        var y, top, end: Double
    }
    private final class Stands { var place: Place? }

    func body(content: Content) -> some View {
        let screen = focus.screen
        return content
            .contentMargins(.top, ReadingFocus.over, for: .scrollContent)
            // The card's room stays when it goes: a change here moves the words by as much, wherever they were
            // (measured, 24 Dec 2026), and iOS's movement would then be taken for the reader's. The tab bar's too: iOS
            // takes back its 49 pt when it goes, and the foot of a page then rested lower and turned at no pull at all
            // (measured on iOS 26, 25 Dec 2026).
            .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: max(1, held ?? focus.card)) }
            .onChange(of: under) { _, now in held = now ? focus.card : nil }
            .contentMargins(.bottom, max(0, focus.bar - focus.covered), for: .scrollContent)
            .ignoresSafeArea(.container, edges: .bottom)
            .overlay(alignment: .top) {
                SoftEdge(edge: .top, dark: night, solid: max(1, focus.card - 6), blurs: true)
                    // With the card away, just under the clock.
                    .offset(y: focus.on ? -focus.card - 2 : 0)
                    .opacity(under ? 1 : 0)
                    .animation(.easeOut(duration: 0.2), value: under)
            }
            .tabBarScrim(dark: night, hidden: focus.on, blurs: true)
            .onScrollPhaseChange { _, phase in
                // Moved by hand, or gliding on from it. What the app scrolls itself says nothing about reading.
                reading = phase == .interacting || phase == .decelerating
                if inView, !reading { focus.rested() }
            }
            .onScrollGeometryChange(for: Place.self) { g in
                Place(y: g.contentOffset.y.rounded(), top: -g.contentInsets.top.rounded(),
                      end: ReadingFocus.end(g, screen: screen).rounded())
            } action: { _, now in
                if under != (now.y > now.top + 8) { under.toggle() }
                stands.place = now
                if inView { focus.moved(to: now.y, top: now.top, end: now.end, byHand: reading) }
            }
            .onChange(of: inView) { _, now in
                guard now, let place = stands.place else { return }
                focus.rested()
                focus.moved(to: place.y, top: place.top, end: place.end, byHand: false)
            }
    }
}
