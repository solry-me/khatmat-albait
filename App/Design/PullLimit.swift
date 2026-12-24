import SwiftUI
import UIKit

extension View {
    /// On what is inside a scroll view: pulled down past its top, the page gives less and less and stops, as far as
    /// there is anything to see. iOS lets go of it only at half the screen, and Home was all sky, its house gone (owner,
    /// 25 Dec 2026: "this drag effect is getting out of hand make it impossible to drag further than needed").
    /// `free`: this far it follows the finger as iOS has it, for a page whose pull does something.
    func pullsNoFurther(than limit: CGFloat = 72, free: CGFloat = 0) -> some View {
        background(alignment: .top) {
            PullLimit(limit: limit, free: free).frame(height: 1).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

private struct PullLimit: UIViewRepresentable {
    let limit, free: CGFloat

    func makeUIView(context: Context) -> Holder { Holder() }
    func updateUIView(_ view: Holder, context: Context) {
        view.limit = limit
        view.free = free
    }

    final class Holder: InScroll {
        var limit: CGFloat = 72, free: CGFloat = 0
        private var watch: NSKeyValueObservation?
        private var holding = false

        override func found(_ scroll: UIScrollView) {
            watch = scroll.observe(\.contentOffset) { [weak self] scroll, _ in
                MainActor.assumeIsolated { self?.hold(scroll) }
            }
        }

        private func hold(_ scroll: UIScrollView) {
            let top = -scroll.adjustedContentInset.top, past = top - scroll.contentOffset.y
            guard !holding, past > free else { return }
            let room = max(1, limit - free), over = past - free
            // Under the finger it gives less the further it goes. Let go, it comes back as iOS has it, from there.
            let given = scroll.isTracking ? free + room * (1 - exp(-over / room)) : min(limit, past)
            guard abs(given - past) > 0.1 else { return }
            holding = true
            scroll.contentOffset.y = top - given
            holding = false
        }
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
