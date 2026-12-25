import SwiftUI
import UIKit
import WirdCore

/// The mushaf's pages as one long sheet: under the page being read hangs the next one, and over it the one before, each
/// where it would be if they were joined. Pulled at its foot (or down at its top) the sheet follows the finger, no
/// further than the neighbour's own place; let go past the mark, it goes on there from the speed the finger had.
///
/// The slide is Core Animation's and is on its way before anything else is done, so nothing the app does then can hold
/// it. It was SwiftUI's own animation, begun after the page had been marked and saved (a tenth of a second on a slow
/// machine) while iOS was already springing the old page back, and it started from rest (owner, 25 Dec 2026: "I still
/// don't think the reader page slide is smooth enough"). What is moved is only what each scroll view shows
/// (`sublayerTransform`): no frame changes, so SwiftUI and the safe areas know nothing of it.
@MainActor
final class PageSheet: NSObject {
    nonisolated static let content = "a page's content"
    /// How far it is pulled before letting go turns it. The finger's own distance: the sheet goes with it.
    nonisolated static let mark: CGFloat = 96

    /// The page being read, and those either side of it, if any.
    private(set) var page = 0
    var before: Int?, next: Int?
    /// The screen's height, on which a page ends (`ReadingFocus.end`).
    var screen: CGFloat = 874
    /// Stands a page where it begins, with the card there or away (`ReadingFocus.stand`).
    var stand: (ScrollHand) -> Void = { _ in }
    /// A neighbour is wanted, laid out but unseen; one is to show, or none.
    var prepare: (Int) -> Void = { _ in }
    var show: (Int?) -> Void = { _ in }
    /// Let go past the mark, moving at this speed (points a second, down the screen).
    var turn: (_ to: Int, _ speed: CGFloat) -> Void = { _, _ in }

    private var hands: [Int: ScrollHand] = [:]
    /// Where the next page's edge stands in each page's own content.
    private var feet: [Int: CGFloat] = [:]
    private weak var scroll: UIScrollView?
    private var watch: NSKeyValueObservation?
    private var holding = false
    /// The ends the finger came down at: a page hardly taller than the screen has both.
    private(set) var fromFoot = false
    private var fromTop = false
    private enum End { case foot, top }
    /// The end the page has been pulled past, and where it and the finger were then.
    private var passed: (end: End, finger: CGFloat, page: CGFloat)?
    private var shown: Int?, ready = false
    private let ordinary = HeldPull()
    private(set) var sliding = false
    private let tap = UIImpactFeedbackGenerator(style: .medium)

    // MARK: The pages

    func hand(of page: Int) -> ScrollHand {
        if let hand = hands[page] { return hand }
        // Those gone: one whose page is still there is being used, however far off.
        hands = hands.filter { abs($0.key - page) < 3 || $0.value.view != nil }
        let hand = ScrollHand()
        hand.found = { [weak self] in if self?.page == page { self?.follow(page) } else { self?.join() } }
        hands[page] = hand
        return hand
    }

    func foot(of page: Int, at y: CGFloat) {
        feet[page] = y
        join()
    }

    /// The one before hangs by its foot; the one after only by its top.
    func isLaidOut(_ other: Int) -> Bool { (other > page || feet[other] != nil) && (hands[other]?.view?.contentSize.height ?? 0) > 1 }

    /// From now on this is the page under the finger.
    func follow(_ page: Int) {
        self.page = page
        guard let view = hand(of: page).view, view !== scroll else { return }
        scroll?.panGestureRecognizer.removeTarget(self, action: #selector(panned))
        scroll = view
        view.panGestureRecognizer.addTarget(self, action: #selector(panned))
        watch = view.observe(\.contentOffset) { [weak self] _, _ in MainActor.assumeIsolated { self?.moved() } }
    }

    /// No finger on the page and nothing gliding: a good moment to lay out a neighbour.
    var isStill: Bool { scroll.map { !$0.isTracking && !$0.isDecelerating } ?? true }

    private func lowest(_ view: UIScrollView) -> CGFloat {
        max(-view.adjustedContentInset.top, view.contentSize.height + view.adjustedContentInset.bottom - screen)
    }

    /// Where its first line's card, and the edge of the page after it, are on the screen when it isn't moved by us.
    private func topOf(_ page: Int) -> CGFloat? {
        guard let hand = hands[page], let view = hand.view else { return nil }
        return hand.origin - view.contentOffset.y
    }
    private func edgeOf(_ page: Int) -> CGFloat? {
        guard let foot = feet[page], let top = topOf(page) else { return nil }
        return top + foot
    }

    private func place(_ page: Int, by y: CGFloat) { hands[page]?.view?.layer.sublayerTransform = CATransform3DMakeTranslation(0, y, 0) }

    /// Both neighbours to where they hang from this page.
    private func join() {
        guard !sliding, let own = topOf(page) else { return }
        if let next, let foot = edgeOf(page), let top = topOf(next) { place(next, by: foot - top) }
        if let before, let foot = edgeOf(before) { place(before, by: own - foot) }
    }

    /// Beginning a pull, or a turn by a press: the next one at its top, the one before at its foot.
    private func bring(_ neighbour: Int) {
        guard let hand = hands[neighbour], let view = hand.view else { return prepare(neighbour) }
        if neighbour > page { stand(hand) } else { view.setContentOffset(CGPoint(x: view.contentOffset.x, y: lowest(view)), animated: false) }
        if !isLaidOut(neighbour) { prepare(neighbour) }
    }

    // MARK: The finger

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        guard let view = scroll else { return }
        switch pan.state {
        case .began:
            // From the foot already in view, or from the top. A long scroll that runs into an end is reading, not turning:
            // it shot through three pages and counted them all read (the robot finger, 23 Dec 2026).
            // Nor is a page caught past the mark: its glide threw it there, and a touch would have turned it and counted it.
            let past = view.contentOffset.y - lowest(view)
            fromFoot = !sliding && next != nil && past >= -16 && past < Self.mark
            fromTop = !sliding && before != nil && view.contentOffset.y + view.adjustedContentInset.top <= 16
            passed = nil
            if fromFoot, let next { bring(next) }
            if fromTop, let before { bring(before) }
            if fromFoot || fromTop { tap.prepare() }
            moved()
        case .ended:
            let speed = pan.velocity(in: nil).y, to = ready ? (passed?.end == .top ? before : next) : nil
            letGo()
            if let to { turn(to, speed) }
        case .cancelled, .failed:
            letGo()
        default: break
        }
    }

    private func letGo() {
        fromFoot = false
        fromTop = false
        passed = nil
    }

    /// The page has moved, by the finger, the glide or the spring back.
    private func moved() {
        guard !holding, !sliding, let view = scroll else { return }
        // A scroll that ran into the top only gives a little, as everywhere (`pullsNoFurther`).
        if !fromTop { ordinary.hold(view) }
        let y = view.contentOffset.y, end = lowest(view), top = -view.adjustedContentInset.top
        if view.isTracking, let to = given(y, top: top, end: end, view), abs(to - y) > 0.25 {
            holding = true
            view.contentOffset.y = to
            holding = false
        }
        join()
        let at = view.contentOffset.y
        // Past the mark the next page itself stands where its name was; the one before shows as it comes.
        let up = at - end, down = top - at
        let mark = Self.mark - (ready ? 14 : 0)
        let pulled = passed?.end
        let past = (pulled == .foot && up >= mark) || (pulled == .top && down >= mark)
        if past != ready {
            ready = past
            if past { tap.impactOccurred() }
        }
        var see: Int?
        if ready, pulled == .foot { see = next } else if (pulled == .top && down > 3) || (shown != nil && shown == before && down > 1) { see = before }
        if see != shown { shown = see; show(see) }
    }

    /// Where the finger has the page, once it is past an end. iOS would let it lag behind, by half and then more.
    private func given(_ y: CGFloat, top: CGFloat, end: CGFloat, _ view: UIScrollView) -> CGFloat? {
        let finger = view.panGestureRecognizer.translation(in: nil).y
        if passed == nil {
            if fromFoot, y > end { passed = (.foot, finger, y) } else if fromTop, y < top { passed = (.top, finger, y) }
        }
        if let passed {
            let to = passed.page + passed.finger - finger
            switch passed.end {
            case .foot:
                if to <= end { self.passed = nil; return nil }
                var limit = end + 420
                // The next page's own place, and no further; but past the mark, or it could never be turned.
                if let next, let foot = edgeOf(page), let own = topOf(next) { limit = max(end + Self.mark + 8, view.contentOffset.y + foot - own) }
                return min(limit, to)
            case .top:
                if to >= top { self.passed = nil; return nil }
                var limit = top - 420
                if let before, let foot = edgeOf(before), let own = topOf(page) { limit = min(top - Self.mark - 8, view.contentOffset.y - (foot - own)) }
                return max(limit, to)
            }
        }
        return nil
    }

    // MARK: The slide

    /// The whole sheet to the new page's place, from where it is and as fast as it was going.
    func slide(to new: Int, speed: CGFloat, still: Bool) {
        let old = page
        bring(new)
        guard let from = hands[old]?.view, let to = hands[new]?.view else { return }
        let end = lowest(from), top = -from.adjustedContentInset.top
        join()
        let hung = to.layer.sublayerTransform.m42
        // The old page rests, as far as iOS knows, and is moved by as much as it was pulled: left past its end, any change to it
        // would have sent it back with a jump.
        let rest = min(max(from.contentOffset.y, top), end), pulled = rest - from.contentOffset.y
        sliding = true
        from.setContentOffset(CGPoint(x: from.contentOffset.x, y: rest), animated: false)
        place(old, by: pulled - hung)
        place(new, by: 0)
        shown = nil
        ready = false
        if !still, abs(hung) > 1 {
            let ways: [(UIScrollView, CGFloat, CGFloat)] = [(from, pulled, pulled - hung), (to, hung, 0)]
            for (view, start, finish) in ways {
                let spring = CASpringAnimation(keyPath: "sublayerTransform")
                spring.mass = 1
                spring.stiffness = 180
                spring.damping = 2 * sqrt(180)      // comes to rest and doesn't pass it
                spring.initialVelocity = min(14, max(0, speed / -hung))
                spring.duration = spring.settlingDuration
                // Every frame a ProMotion screen has.
                spring.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
                spring.fromValue = NSValue(caTransform3D: CATransform3DMakeTranslation(0, start, 0))
                spring.toValue = NSValue(caTransform3D: CATransform3DMakeTranslation(0, finish, 0))
                view.layer.add(spring, forKey: "page")
            }
        }
        // On its way now, whatever the app has to do next.
        CATransaction.flush()
    }

    /// The new page is in its place; or, `at once`, another was opened meanwhile and nothing may still be on its way.
    func land(atOnce: Bool = false) {
        sliding = false
        letGo()
        shown = nil
        ready = false
        for (page, hand) in hands where atOnce || page != self.page { hand.view?.layer.removeAnimation(forKey: "page") }
        place(page, by: 0)
        join()
    }

    /// The mushaf is closed: what it was given holds the reader, which holds this.
    func forget() {
        stand = { _ in }
        prepare = { _ in }
        show = { _ in }
        turn = { _, _ in }
    }
}
