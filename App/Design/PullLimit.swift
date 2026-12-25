import SwiftUI
import UIKit
import WirdCore

extension View {
    /// On what is inside a scroll view: pulled down past its top, the page gives less and less (`PullResistance`), as far
    /// as there is anything to see. iOS lets go of it only at half the screen, and Home was all sky, its house gone
    /// (owner, 25 Dec 2026: "make it impossible to drag further than needed").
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

/// A finger's pull past the top of a page. Let go, the page comes back as iOS has it, from there. (A class: moving the page
/// calls this again before it has returned.)
@MainActor
final class HeldPull {
    /// Where the finger and the page were when it took hold of it past its top.
    private var caught: (finger: CGFloat, page: CGFloat)?
    private var holding = false

    func hold(_ scroll: UIScrollView) {
        guard !holding else { return }
        let top = -scroll.adjustedContentInset.top, past = top - scroll.contentOffset.y
        let pan = scroll.panGestureRecognizer
        // Only once it has begun to pull: until then the pan still tells of the finger before.
        guard scroll.isTracking, pan.state == .began || pan.state == .changed else { caught = nil; return }
        let finger = pan.translation(in: nil).y
        if caught == nil, past > 0 { caught = (finger, past) }
        guard let caught else { return }
        let given = PullResistance.page(caught: caught.page, moved: finger - caught.finger)
        guard given > 0 else { self.caught = nil; return }
        guard abs(given - past) > 0.1 else { return }
        holding = true
        scroll.contentOffset.y = top - given
        holding = false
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
