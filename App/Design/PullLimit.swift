import SwiftUI
import UIKit
import WirdCore

extension View {
    /// On what is inside a scroll view: pulled past its top or its foot, the page gives less and less (`PullResistance`),
    /// as far as there is anything to see. Left to iOS it goes half the screen: Home was all sky, its house gone, and at
    /// its foot all black under one card.
    func pullsNoFurther() -> some View {
        background(alignment: .top) { PullLimit().frame(height: 1).allowsHitTesting(false).accessibilityHidden(true) }
    }
}

private struct PullLimit: UIViewRepresentable {
    func makeUIView(context: Context) -> Holder { Holder() }
    func updateUIView(_ view: Holder, context: Context) {}

    final class Holder: InScroll {
        private var watch: NSKeyValueObservation?
        private let pull = HeldPull()

        override func found(_ scroll: UIScrollView) {
            watch = scroll.observe(\.contentOffset) { [weak self] scroll, _ in
                MainActor.assumeIsolated { self?.pull.hold(scroll) }
            }
        }
    }
}

/// A finger's pull past either end of a page, the same at both. Let go, the page comes back as iOS has it, from there. (A
/// class: moving the page calls this again before it has returned.)
@MainActor
final class HeldPull {
    private enum End { case top, foot }
    /// The end the page was pulled past, and where the finger and the page were when it took hold of it there.
    private var caught: (end: End, finger: CGFloat, page: CGFloat)?
    private var holding = false
    /// For the tests: how far this pull has got.
    private var furthest: CGFloat = 0

    func hold(_ scroll: UIScrollView) {
        let top = -scroll.adjustedContentInset.top
        hold(scroll, top: top, foot: max(top, scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height))
    }

    /// `top` and `foot`: where the page rests at its ends; nil for one that something else holds.
    func hold(_ scroll: UIScrollView, top: CGFloat?, foot: CGFloat?) {
        guard !holding else { return }
        let pan = scroll.panGestureRecognizer
        // Only once it has begun to pull: until then the pan still tells of the finger before.
        guard scroll.isTracking, pan.state == .began || pan.state == .changed else { return letGo() }
        let finger = pan.translation(in: nil).y, y = scroll.contentOffset.y
        if caught == nil {
            if let top, y < top { caught = (.top, finger, top - y) } else if let foot, y > foot { caught = (.foot, finger, y - foot) }
        }
        guard let caught, let rest = caught.end == .top ? top : foot else { return letGo() }
        let out: CGFloat = caught.end == .top ? 1 : -1       // the finger's way past this end
        let given = PullResistance.page(caught: caught.page, moved: (finger - caught.finger) * out)
        guard given > 0 else { return letGo() }
        furthest = max(furthest, given)
        let to = rest - given * out
        guard abs(to - y) > 0.1 else { return }
        holding = true
        scroll.contentOffset.y = to
        holding = false
    }

    private func letGo() {
        if let caught, furthest > 20 { SwipeLog.note("PULL past the \(caught.end), at most \(Int(furthest))") }
        caught = nil
        furthest = 0
    }
}

/// The UIKit scroll view a SwiftUI page is in, for what SwiftUI can't ask of it.
@MainActor
final class ScrollHand {
    fileprivate(set) weak var view: UIScrollView?
    fileprivate weak var finder: UIView?
    /// Called once it has it.
    var found: (() -> Void)?

    /// Where what is inside begins, in the scroll view's own content. Added up from the frames, which nothing moves.
    var origin: CGFloat {
        var y: CGFloat = 0, at: UIView? = finder
        while let now = at, now !== view { y += now.frame.minY; at = now.superview; if let at, at !== view { y -= at.bounds.minY } }
        return y
    }
}

/// Put behind what is inside a scroll view, it hands that scroll view over.
struct ScrollFinder: UIViewRepresentable {
    let hand: ScrollHand

    func makeUIView(context: Context) -> Finder { Finder() }
    func updateUIView(_ view: Finder, context: Context) { view.hand = hand }

    final class Finder: InScroll {
        var hand: ScrollHand? { didSet { if hand !== oldValue, let scroll { give(scroll) } } }
        override func found(_ scroll: UIScrollView) { give(scroll) }

        private func give(_ scroll: UIScrollView) {
            hand?.view = scroll
            hand?.finder = self
            hand?.found?()
        }
    }
}

/// A view with nothing to see that finds the scroll view it is in.
class InScroll: UIView {
    private(set) weak var scroll: UIScrollView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { nil }

    func found(_ scroll: UIScrollView) {}

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        var above = superview
        while let view = above, !(view is UIScrollView) { above = view.superview }
        guard let now = above as? UIScrollView, now !== scroll else { return }
        scroll = now
        found(now)
    }
}
