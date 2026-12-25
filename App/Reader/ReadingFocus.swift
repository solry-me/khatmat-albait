import SwiftUI
import WirdCore

/// The words alone, as in Books (owner, 24 Dec 2026: "the read focus thing … something like reading on a Books
/// app"): reading on, the card and the tab bar slide away together; scrolling back a little brings both back, and a
/// tap on the page does either. The same in both layouts. Whenever the app itself takes the reader somewhere (a page
/// opened from the index, the next sura, the same one again) both are there, and they never leave the card's place empty
/// (`ReadingMotion`): owner, 24 Dec 2026, of a black gap over al-Fatiha, "the card and tab should still be shown".
/// So a page has two places to begin: under the card, and, with the card away, under the clock (`rest`). Going on to
/// the next page or verse leaves the card as it was (owner, 25 Dec 2026: "when i swipe the green card shouldnt appear").
@MainActor
@Observable
final class ReadingFocus {
    /// The words alone.
    private(set) var on = false
    /// The gap between the card and the first line's own.
    static let over: CGFloat = 14
    /// How tall the card is.
    fileprivate(set) var card: CGFloat = 150
    /// How much of the page's foot the tab bar covers when it is there.
    fileprivate(set) var bar: CGFloat = 83
    /// The screen's height, on which the pages end.
    fileprivate(set) var screen: CGFloat = 874
    /// Goes up when a light is to pass over the card.
    private(set) var light = 0
    /// Words stand where the card is, so it can go without leaving a gap.
    @ObservationIgnored private var filled = false
    @ObservationIgnored private var motion = ReadingMotion()
    /// The finger has just brought them back, over the page's first lines.
    @ObservationIgnored private var cameBack = false
    /// The page in view.
    @ObservationIgnored fileprivate var hand: ScrollHand? { didSet { cameBack = false } }
    /// A page is on its way in: where it stands says nothing until it's there.
    @ObservationIgnored var turning = false {
        didSet {
            guard oldValue, !turning, let view = hand?.view else { return }
            filled = ReadingMotion.filled(at: view.contentOffset.y, top: -view.adjustedContentInset.top, room: card)
            if on, !filled { show() }
        }
    }

    /// A tap on the page. At its top, its first line goes up into the card's place, and comes down again with it.
    func toggle() {
        guard !on, !filled else { return set(!on) }
        guard let hand, canStand(hand) else { return }
        set(true)
        rest()
    }
    func show() { set(false) }

    /// The page in view stands where it begins, whether the card is there or not.
    func rest(animated: Bool = true) {
        guard let hand else { return }
        if on, !canStand(hand) { set(false) }
        stand(hand, animated: animated)
    }

    /// The page that is about to be the one in view.
    func take(_ hand: ScrollHand) { self.hand = hand }

    /// Whether a page is long enough to begin under the clock.
    func canStand(_ hand: ScrollHand) -> Bool {
        guard let view = hand.view else { return false }
        return view.contentSize.height + view.adjustedContentInset.bottom - view.bounds.height >= card - view.adjustedContentInset.top - 1
    }

    func stand(_ hand: ScrollHand, animated: Bool = false) {
        guard let view = hand.view else { return }
        let y = (on ? card : 0) - view.adjustedContentInset.top
        guard abs(view.contentOffset.y - y) > 0.5 else { return }
        let move = { view.setContentOffset(CGPoint(x: view.contentOffset.x, y: y), animated: false) }
        guard animated, !UIAccessibility.isReduceMotionEnabled else { return move() }
        UIView.animate(withDuration: 0.42, delay: 0, usingSpringWithDamping: 1, initialSpringVelocity: 0,
                       options: [.allowUserInteraction, .beginFromCurrentState], animations: move)
    }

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
            if let hide = motion.moved(to: y, top: top, end: end, room: card, hidden: on) {
                set(hide, byHand: true)
                cameBack = !hide
            }
        } else {
            motion.placed(at: y, top: top, end: end)
            if on, !filled, !turning { set(false, byHand: true) }
        }
    }
    /// `still`: no finger on it, and nothing gliding.
    fileprivate func rested(still: Bool) {
        motion.rested()
        guard still else { return }
        // Pulled down from under the clock and let go halfway, the page comes down the rest of the way.
        if cameBack, !on, begins, let hand { stand(hand, animated: true) }
        cameBack = false
    }

    /// The page in view stands no further down than where it begins with the card away.
    private var begins: Bool { hand?.view.map { $0.contentOffset.y + $0.adjustedContentInset.top <= card + 24 } ?? false }

    /// Where a page comes to rest at its end. By the screen, on which it ends: what iOS calls visible and what it calls
    /// the bounds both change as the tab bar comes and goes, and neither by as much as the page does.
    nonisolated static func end(_ g: ScrollGeometry, screen: CGFloat) -> CGFloat {
        max(-g.contentInsets.top, g.contentSize.height + g.contentInsets.bottom - screen)
    }

    private func set(_ hide: Bool, byHand: Bool = false) {
        let hide = hide && !VoiceOver.orSwitchControl
        guard hide != on else { return }
        // It comes back over the page's first lines, so they make way for it; under a finger, the finger does that.
        let begins = begins
        withAnimation(UIAccessibility.isReduceMotionEnabled ? .easeInOut(duration: 0.2) : .smooth(duration: 0.34)) { on = hide }
        if !hide, !byHand, begins, let hand { stand(hand, animated: true) }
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
    /// focus how it is read. `hand`: that scroll (`ScrollFinder` inside it). `inView`: false for a page on its way out,
    /// or waiting to come.
    func readsUnder(_ focus: ReadingFocus, hand: ScrollHand, night: Bool, inView: Bool = true) -> some View {
        modifier(ReadsUnder(focus: focus, hand: hand, night: night, inView: inView)).softEdges()
    }
}

private struct ReadsUnder: ViewModifier {
    let focus: ReadingFocus
    let hand: ScrollHand
    let night: Bool
    let inView: Bool
    @State private var reading = false
    /// What has gone by: nothing yet, something under the card, or something under the clock as well. At rest, in
    /// either place, the first line's card stands whole.
    @State private var gone = 0
    /// The card's room, held while the page is scrolled: a notice from the family makes the card taller, and the line
    /// being read would have jumped down by as much. Back at the top the page makes way for it.
    @State private var held: CGFloat?
    /// Where the page stands, kept for when it comes into view: laid out ahead, it told the focus nothing.
    @State private var stands = Stands()

    private struct Place: Equatable {
        var y, top, end: Double
    }
    private final class Stands {
        var place: Place?
        /// A finger has begun to pull, and the page hasn't been seen to move for it yet.
        var owed = false
    }

    func body(content: Content) -> some View {
        let screen = focus.screen, card = focus.card, under = gone > (focus.on ? 1 : 0)
        return content
            .contentMargins(.top, ReadingFocus.over, for: .scrollContent)
            // The card's room stays when it goes: a change here moves the words by as much, wherever they were
            // (measured, 24 Dec 2026), and iOS's movement would then be taken for the reader's. The tab bar's too, as a
            // margin: a `safeAreaInset` lost 49 pt of it when the bar went, and the foot of a page then rested lower and
            // turned at no pull at all. Past the safe area iOS itself keeps no room here (measured on iOS 26, 25 Dec 2026).
            .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: max(1, held ?? focus.card)) }
            .onChange(of: gone > 0) { _, now in held = now ? focus.card : nil }
            .contentMargins(.bottom, focus.bar, for: .scrollContent)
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
                if phase == .interacting { stands.owed = true }
                guard !reading else { return }
                // A phone that stood still hands over a whole drag at once: the finger is up again before the page is seen to
                // move, and the bars didn't come back for it (the slow Macs, 25 Dec 2026). Not for long, or a move of the
                // app's own would be taken for it.
                if stands.owed {
                    Task {
                        try? await Task.sleep(for: .milliseconds(200))
                        stands.owed = false
                    }
                }
                if inView { focus.rested(still: phase == .idle) }
            }
            .onScrollGeometryChange(for: Place.self) { g in
                Place(y: g.contentOffset.y.rounded(), top: -g.contentInsets.top.rounded(),
                      end: ReadingFocus.end(g, screen: screen).rounded())
            } action: { _, now in
                let by = now.y > now.top + card + 8 ? 2 : now.y > now.top + 8 ? 1 : 0
                if gone != by { gone = by }
                stands.place = now
                let late = stands.owed && !reading
                stands.owed = false
                guard inView else { return }
                focus.moved(to: now.y, top: now.top, end: now.end, byHand: reading || late)
                if late { focus.rested(still: true) }
            }
            .onChange(of: inView, initial: true) { _, now in
                guard now else { return }
                focus.hand = hand
                guard let place = stands.place else { return }
                focus.rested(still: false)
                focus.moved(to: place.y, top: place.top, end: place.end, byHand: false)
            }
    }
}
