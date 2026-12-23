import os
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The one swipe that marks a verse read, the same in setup and in the mushaf. The card follows the
/// finger either way and uncovers a green tick; past a short distance, or with a light flick, it
/// leaves; otherwise it springs back.
///
/// Setup had a gesture of its own and the mushaf had the list's, which wants most of a row's width
/// before it counts (owner, 23 Dec 2026, on his phone: "the gestures seem to not match", "i have to
/// commit hard on the swipe", "swiping right and left on the same card repetdly is very jarring").
/// It is a modifier so that only the card's position changes while it moves: the verse itself isn't
/// drawn again for every step of the finger.
struct SwipeToRead: ViewModifier {
    /// Nil when there is nothing to mark here (a verse still waiting, a part no longer yours).
    let commit: (() -> Void)?
    /// Slide aside now and then to show the gesture, until a finger tries it.
    var teaches = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var x: CGFloat = 0
    @State private var width: CGFloat = 360
    @State private var armed = false
    @State private var leaving = false
    @State private var touched = false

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
            .modifier(SidewaysPan(enabled: commit != nil && !leaving, moved: moved, ended: ended))
            .sensoryFeedback(.impact(weight: .light), trigger: armed) { _, now in now }
            .task(id: teaches && !touched && commit != nil) { await teach() }
    }

    /// What the card leaves bare as it moves: a palm disc with a tick, in the middle of that gap and no wider
    /// than it, growing as the card goes. Nothing lies behind the card itself: a green slab as large as the card
    /// showed for an instant round its corners as it left, and on the far side as it sprang back (owner, 24 Dec
    /// 2026: "the green thing that pops up leaves some visual artificant for a split second").
    private var under: some View {
        HStack(spacing: 0) {
            tick(in: x)
            Spacer(minLength: 0)
            tick(in: -x)
        }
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
private struct SidewaysPan: ViewModifier {
    let enabled: Bool
    let moved: (CGFloat) -> Void
    let ended: (_ distance: CGFloat, _ speed: CGFloat, _ travel: CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(PanRecognizer(enabled: enabled, moved: moved, ended: ended))
        } else {
            content.modifier(DragFallback(enabled: enabled, moved: moved, ended: ended))
        }
    }
}

@available(iOS 18.0, *)
private struct PanRecognizer: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let moved: (CGFloat) -> Void
    let ended: (_ distance: CGFloat, _ speed: CGFloat, _ travel: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Direction { Direction() }

    func makeUIGestureRecognizer(context: Context) -> AcrossPan {
        let pan = AcrossPan()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ pan: AcrossPan, context: Context) { pan.isEnabled = enabled }

    func handleUIGestureRecognizerAction(_ pan: AcrossPan, context: Context) {
        // Less the ten points it takes to tell a swipe from a tap, so the card doesn't start with a jump. Never
        // more: on a busy phone the swipe is noticed late, and measured from there a full pull counted as a
        // short one (the robot finger, 23 Dec 2026).
        let travel = pan.way.x
        let distance = travel > 0 ? max(0, travel - 10) : min(0, travel + 10)
        if pan.state != .changed { SwipeLog.note("state \(pan.state.rawValue) way \(pan.way.x) speed \(pan.velocity(in: nil).x) in \(pan.lasted)") }
        switch pan.state {
        case .began, .changed: moved(distance)
        case .ended: ended(distance, pan.velocity(in: nil).x, travel)
        case .cancelled, .failed: ended(0, 0, 0)
        default: break
        }
    }

    final class Direction: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? AcrossPan else { return true }
            let across = abs(pan.way.x) > abs(pan.way.y) * 1.15
            SwipeLog.note("begin? \(across) way \(pan.way.x),\(pan.way.y)")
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
/// `translation` can still say zero at the moment it asks whether to begin, when a busy phone hands over the
/// whole swipe at once: the swipe was taken for "not sideways" and dropped, and the card never moved (the robot
/// finger, three swipes in eleven, 24 Dec 2026).
@available(iOS 18.0, *)
private final class AcrossPan: UIPanGestureRecognizer {
    private var from = CGPoint.zero, to = CGPoint.zero
    private var fresh = true
    private var began: TimeInterval = 0, latest: TimeInterval = 0
    /// Seconds since the finger came down, by the touches' own time.
    var lasted: TimeInterval { latest - began }
    var way: CGPoint { CGPoint(x: to.x - from.x, y: to.y - from.y) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if fresh, let touch = touches.first {
            from = touch.location(in: nil)
            to = from
            fresh = false
            began = touch.timestamp
            latest = began
        }
        SwipeLog.note("down")
        super.touchesBegan(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { to = touch.location(in: nil); latest = touch.timestamp }
        super.touchesMoved(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { to = touch.location(in: nil); latest = touch.timestamp }
        SwipeLog.note("up way \(way.x) in \(lasted) state \(state.rawValue)")
        super.touchesEnded(touches, with: event)
    }

    /// The way is kept until the next finger, for whoever still reads it as the swipe ends.
    override func reset() {
        super.reset()
        fresh = true
    }

    /// The card is a button too, and its press must not take the swipe away.
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}

/// Before iOS 18: SwiftUI's own drag, its direction settled once at the start.
private struct DragFallback: ViewModifier {
    let enabled: Bool
    let moved: (CGFloat) -> Void
    let ended: (_ distance: CGFloat, _ speed: CGFloat, _ travel: CGFloat) -> Void
    @State private var across: Bool?
    /// False again when the drag ends, and when the system takes it away (which `onEnded` never hears of).
    @GestureState private var live = false

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 12, coordinateSpace: .global)
                .updating($live) { _, live, _ in live = true }
                .onChanged { drag in
                    let sideways = across ?? (abs(drag.translation.width) > abs(drag.translation.height) * 1.15)
                    if across == nil { across = sideways }
                    if sideways { moved(drag.translation.width) }
                }
                .onEnded { drag in
                    if across == true { ended(drag.translation.width, drag.velocity.width, drag.translation.width) }
                    across = nil
                },
            including: enabled ? .all : .subviews)
        .onChange(of: live) { _, now in
            guard !now else { return }
            DispatchQueue.main.async {
                if across == true { ended(0, 0, 0) }
                across = nil
            }
        }
    }
}
