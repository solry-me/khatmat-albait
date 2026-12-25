import os
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The one swipe that marks a verse read, the same in setup and in the mushaf. The card follows the finger either way
/// and uncovers a green tick; past a short distance, or with a light flick, it leaves; otherwise it springs back. (A
/// list's own swipe wants most of a row's width before it counts.)
///
/// It is a modifier so that only the card's position changes while it moves: the verse itself isn't drawn again for
/// every step of the finger.
struct SwipeToRead: ViewModifier {
    /// Nil when there is nothing to mark here (a verse still waiting, a part no longer yours).
    let commit: (() -> Void)?
    /// Slide aside now and then to show the gesture, until a finger tries it.
    private let teaches: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var x: CGFloat
    @State private var width: CGFloat = 360
    @State private var armed = false
    @State private var leaving = false
    @State private var touched = false
    /// On its way back in: nothing is being marked, so there is no tick over the words of the verse making room for it.
    @State private var returning: Bool

    /// `returns`: taken back, the card comes in from the side, as it went.
    init(commit: (() -> Void)?, teaches: Bool = false, returns: Bool = false) {
        self.commit = commit
        self.teaches = teaches
        _x = State(initialValue: returns ? -420 : 0)
        _returning = State(initialValue: returns)
    }

    /// Far enough to count: about a fifth of the card.
    private var reach: CGFloat { min(84, width * 0.24) }
    /// A flick: this fast (points a second), however short.
    private static let flick: CGFloat = 320
    /// Back to its place, and never past it to the other side.
    private static let back = Animation.spring(response: 0.34, dampingFraction: 1)

    func body(content: Content) -> some View {
        content
            // The verse keeps its own reading direction; the slide is in points across the screen (a
            // right-to-left page turns an offset round, and the card left against the finger).
            .environment(\.layoutDirection, .rightToLeft)
            .offset(x: x)
            .background { under }
            .environment(\.layoutDirection, .leftToRight)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(SidewaysPan(enabled: commit != nil && !leaving, moved: moved, ended: ended))
            .sensoryFeedback(.impact(weight: .light), trigger: armed) { _, now in now }
            .onAppear {
                guard x != 0, !touched else { return }
                withAnimation(reduceMotion ? nil : Self.back) { x = 0 } completion: { returning = false }
            }
            .task(id: teaches && !touched && commit != nil) { await teach() }
    }

    /// What the card leaves bare as it moves: a palm disc with a tick, in the middle of that gap and no wider than it,
    /// growing as the card goes. Nothing lies behind the card itself: a green slab as large as the card shows for an
    /// instant round its corners.
    private var under: some View {
        HStack(spacing: 0) {
            tick(in: x)
            Spacer(minLength: 0)
            tick(in: -x)
        }
        .opacity(returning ? 0 : 1)
        .accessibilityHidden(true)
    }

    /// One side's own tick: it stays on its side while the card comes and goes.
    private func tick(in bare: CGFloat) -> some View {
        let gap: CGFloat = leaving && bare > 0 ? max(reach, 64) : max(0, bare)
        let side: CGFloat = max(0, min(42, gap - 14))
        return Circle().fill(Palette.palm)
            .overlay {
                Image(systemName: "checkmark").font(.system(size: 19, weight: .heavy))
                    .foregroundStyle(Palette.onAccent)
                    .scaleEffect(side / 42)
            }
            .frame(width: side, height: side)
            .scaleEffect(armed ? 1.12 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: armed)
            .opacity(leaving ? 0 : Double(min(1, gap / reach)))
            .frame(width: gap)
    }

    private func moved(_ distance: CGFloat) {
        touched = true
        returning = false
        // Interactive: it catches a card still springing back without a jump.
        withAnimation(.interactiveSpring(response: 0.08, dampingFraction: 0.95)) { x = distance }
        let past = abs(distance) >= reach
        if past != armed { armed = past }
    }

    /// `travel` is the finger's whole way, from where it first touched: a quick flick can be over before the
    /// card has moved with it at all.
    private func ended(_ distance: CGFloat, _ speed: CGFloat, _ travel: CGFloat) {
        let flicked = abs(speed) > Self.flick && abs(travel) > 24 && (speed > 0) == (travel > 0)
        // Pulled out, then clearly thrown back: a change of mind.
        let returned = abs(speed) > Self.flick && (speed > 0) != (distance > 0)
        guard let commit, !returned, flicked || abs(distance) >= reach else {
            armed = false
            withAnimation(Self.back) { x = 0 }
            return
        }
        let away = (travel > 0 ? 1 : -1) * (width + 60)
        withAnimation(.easeOut(duration: reduceMotion ? 0 : 0.2)) {
            leaving = true
            x = away
        }
        Task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 130))
            commit()
            // Still here (nothing was marked): back to its place.
            try? await Task.sleep(for: .milliseconds(700))
            armed = false
            leaving = false
            withAnimation(Self.back) { x = 0 }
        }
    }

    private func teach() async {
        if ScreenshotMode.screen == "reader-teach" { if teaches { x = 64 }; return }
        guard teaches, !touched, commit != nil, !reduceMotion, ScreenshotMode.screen == nil else { return }
        try? await Task.sleep(for: .seconds(1.2))
        while !Task.isCancelled && !touched {
            withAnimation(.easeInOut(duration: 0.45)) { x = 64 }
            try? await Task.sleep(for: .seconds(0.75))
            if touched || Task.isCancelled { return }
            withAnimation(Self.back) { x = 0 }
            try? await Task.sleep(for: .seconds(4))
        }
    }
}

/// A sideways drag that leaves up and down to the page: it only starts when the finger is going
/// across, and once it has started the page doesn't scroll. Distances are the screen's own points.
private struct SidewaysPan: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let moved: (CGFloat) -> Void
    let ended: (_ distance: CGFloat, _ speed: CGFloat, _ travel: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Direction { Direction() }

    func makeUIGestureRecognizer(context: Context) -> AcrossPan {
        let pan = AcrossPan()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.unanswered = { [weak way = context.coordinator] pan in
            let travel = pan.way.x
            way?.ended(Self.distance(travel), pan.pace, travel)
        }
        return pan
    }

    func updateUIGestureRecognizer(_ pan: AcrossPan, context: Context) {
        context.coordinator.ended = ended
        pan.isEnabled = enabled
    }

    /// Less the ten points it takes to tell a swipe from a tap, so the card doesn't start with a jump. Never more: on a
    /// busy phone the swipe is noticed late, and measured from there a full pull would count as a short one.
    private static func distance(_ travel: CGFloat) -> CGFloat { travel > 0 ? max(0, travel - 10) : min(0, travel + 10) }

    func handleUIGestureRecognizerAction(_ pan: AcrossPan, context: Context) {
        guard !pan.isStartingOver else { return }
        let travel = pan.way.x, distance = Self.distance(travel)
        if pan.state != .changed { SwipeLog.note("state \(pan.state.rawValue) way \(pan.way.x) speed \(pan.velocity(in: nil).x) in \(pan.lasted)") }
        switch pan.state {
        case .began, .changed: moved(distance)
        case .ended where !pan.isAnswered: pan.isAnswered = true; ended(distance, pan.velocity(in: nil).x, travel)
        case .cancelled where !pan.isAnswered, .failed where !pan.isAnswered: pan.isAnswered = true; ended(0, 0, 0)
        default: break
        }
    }

    final class Direction: NSObject, UIGestureRecognizerDelegate {
        var ended: (_ distance: CGFloat, _ speed: CGFloat, _ travel: CGFloat) -> Void = { _, _, _ in }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? AcrossPan else { return true }
            let across = pan.isFollowing && abs(pan.way.x) > abs(pan.way.y) * 1.15
            SwipeLog.note("begin? \(across) way \(pan.way.x),\(pan.way.y)")
            if across { pan.isAnswered = false }
            return across
        }

        /// The page waits to scroll until this has settled that the finger isn't going across. Left to a race,
        /// on a busy phone the scroll sometimes took a sideways swipe and did nothing with it.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            (other.view as? UIScrollView)?.panGestureRecognizer === other
        }
    }
}

/// What each swipe looked like from inside, for the robot finger's runs only: CI keeps it beside the film
/// (`app.log`), so a swipe that was missed says why.
enum SwipeLog {
    private static let log = Logger(subsystem: "app.khatmatalbait", category: "swipe")
    static func note(_ words: @autoclosure () -> String) {
        guard ScreenshotMode.screen != nil else { return }
        let line = words()
        log.notice("SWIPE \(line, privacy: .public)")
    }
}

/// A pan that keeps its own account of the finger's way across the screen, from where it came down. UIKit's
/// `translation` can still say zero at the moment it asks whether to begin, when a busy phone hands over the whole
/// swipe at once: three swipes in eleven were taken for "not sideways" and dropped.
///
/// And it answers for itself. When the app comes back from standing still and finds a whole swipe waiting, iOS sometimes
/// never passes it on: the card stays, and since the recognizer isn't made ready again, neither does the page scroll nor
/// any later swipe count (three times on slow build machines, each the first touch after a freeze).
private final class AcrossPan: UIPanGestureRecognizer {
    /// A swipe ended and nobody was told.
    var unanswered: (AcrossPan) -> Void = { _ in }
    /// Whoever moves the card has heard how this swipe ended; true too while there is none.
    var isAnswered = true
    /// Being made ready for the next finger: what it says meanwhile is about nothing.
    private(set) var isStartingOver = false
    private var from = CGPoint.zero, to = CGPoint.zero
    private var fresh = true
    /// The finger that came down first: the way is its own. Taken from whichever moved, the space between two thumbs
    /// resting on a card was a swipe.
    private var finger: UITouch?
    private var fingersDown = 0
    /// The first finger is still down, or all are up: on a busy phone iOS may ask about a swipe that is already over. Not
    /// while only a later finger is left.
    var isFollowing: Bool { finger != nil || fingersDown == 0 }
    private var began: TimeInterval = 0, latest: TimeInterval = 0
    /// Where the finger was across, and when, in its last tenth of a second.
    private var lately: [(x: CGFloat, at: TimeInterval)] = []
    /// How fast it was going at the last, points a second. iOS's own `velocity` is gone by the time nobody has answered;
    /// the whole way over the whole time took a card pulled out and thrown back for a swipe.
    var pace: CGFloat {
        guard let first = lately.first, let last = lately.last else { return 0 }
        return (last.x - first.x) / max(0.01, last.at - first.at)
    }
    /// Seconds since the finger came down, by the touches' own time.
    var lasted: TimeInterval { latest - began }
    var way: CGPoint { CGPoint(x: to.x - from.x, y: to.y - from.y) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if fresh, let touch = touches.first {
            finger = touch
            from = touch.location(in: nil)
            to = from
            fresh = false
            isAnswered = true
            began = touch.timestamp
            latest = began
            lately = [(from.x, began)]
            fingersDown = 0
        }
        fingersDown += touches.count
        SwipeLog.note("down")
        super.touchesBegan(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        follow(touches, in: event)
        super.touchesMoved(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        follow(touches, in: event)
        SwipeLog.note("up way \(way.x) in \(lasted) state \(state.rawValue)")
        let swipe = began
        super.touchesEnded(touches, with: event)
        if let finger, touches.contains(finger) { self.finger = nil }
        fingersDown = max(0, fingersDown - touches.count)
        // Told in the same breath, if at all. Begun and not over, another finger is still down: iOS tells when it lifts.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, swipe == self.began, !self.isAnswered, self.state != .began, self.state != .changed else { return }
            SwipeLog.note("never answered, state \(self.state.rawValue)")
            self.isAnswered = true
            self.isStartingOver = true
            let was = self.isEnabled
            self.isEnabled = false      // which is how a recognizer starts over
            self.isEnabled = was
            self.fresh = true           // `reset` is only promised after a gesture iOS knows of
            self.isStartingOver = false
            self.unanswered(self)
        }
    }

    private func follow(_ touches: Set<UITouch>, in event: UIEvent) {
        guard let finger, touches.contains(finger) else { return }
        to = finger.location(in: nil)
        latest = finger.timestamp
        // To a busy phone many moves come as one, with those in between beside it.
        for step in (event.coalescedTouches(for: finger) ?? []) + [finger] { lately.append((step.location(in: nil).x, step.timestamp)) }
        while lately.count > 2, latest - lately[1].at >= 0.1 { lately.removeFirst() }
    }

    /// The way is kept until the next finger, for whoever still reads it as the swipe ends.
    override func reset() {
        super.reset()
        fresh = true
        finger = nil
        fingersDown = 0
    }

    /// The card is a button too, and its press must not take the swipe away.
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}
