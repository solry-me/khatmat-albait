import SwiftUI

/// Where words go out of sight under a bar: iOS's own soft edge, which puts them out of focus (plainest at night), and
/// the page's colour, which stands alone under the bar itself. Lay it over the scroll view, against `edge`; it runs on
/// past the edge by itself. Before iOS 26 the page's colour does it alone.
struct SoftEdge: View {
    let edge: VerticalEdge
    /// The night page or the day's.
    let dark: Bool
    /// How deep the page stands alone. The words come clear of it over `tail`.
    let solid: CGFloat
    /// Out of focus as well: the mushaf. It needs `softEdges()` on the page it lies over.
    let blurs: Bool

    var body: some View {
        let page = dark ? Palette.night : Palette.plainPage
        let away: UnitPoint = edge == .top ? .top : .bottom, near: UnitPoint = edge == .top ? .bottom : .top
        let bar = page.frame(height: solid + Self.beyond).padding(edge == .top ? .top : .bottom, -Self.beyond)
        let words = Group { if #available(iOS 26.0, *), blurs { SystemEdge(edge: edge) } else { Color.clear } }
            .overlay {
                LinearGradient(stops: [.init(color: page, location: 0), .init(color: page.opacity(0.84), location: 0.25),
                                       .init(color: page.opacity(0.5), location: 0.5), .init(color: page.opacity(0.16), location: 0.75),
                                       .init(color: page.opacity(0), location: 1)], startPoint: away, endPoint: near)
            }
            .frame(height: Self.tail)
        VStack(spacing: 0) {
            if edge == .top { bar; words } else { words; bar }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Past the screen's own edge, wherever it's moved to.
    private static let beyond: CGFloat = 120
    private static let tail: CGFloat = 52
}

extension View {
    /// The soft style for the edges of the scroll views in here. Without it iOS 27 draws its hard one over a
    /// `ScrollView`, whatever `SystemEdge` asks for: a line straight through the words.
    ///
    /// `top`: false for a page that is pulled down for the one before it. iOS 27 keeps its blur to the page and not to the
    /// screen, so it came down with it, a band across the page coming back (his phone, 26 Dec 2026). It has to be off from
    /// the start and stay off: turned off as the page reaches its top, it is still there a second or two later.
    @ViewBuilder func softEdges(top: Bool = true) -> some View {
        if #available(iOS 26.0, *) { scrollEdgeEffectStyle(.soft, for: .all).scrollEdgeEffectHidden(!top, for: .top) } else { self }
    }
}

/// iOS's soft edge, asked for where this view lies. SwiftUI's `safeAreaBar` asks for it too, but only a bar holding
/// words or controls gets one, and taking that bar away moves the page under it. A blur of our own can't do it: since
/// iOS 27 `UIVisualEffectView` knows only full strength, a grey slab over a line of text.
@available(iOS 26.0, *)
private struct SystemEdge: UIViewRepresentable {
    let edge: VerticalEdge

    func makeUIView(context: Context) -> Strip { Strip(edge: edge) }
    func updateUIView(_ strip: Strip, context: Context) {}

    final class Strip: UIView {
        private let request = UIScrollEdgeElementContainerInteraction()
        private let edge: VerticalEdge
        /// The effect takes the shape of the labels and controls it finds, so there is one, with nothing to see.
        private let label = UILabel()
        /// Times left to look again for a page that wasn't laid out yet.
        private var looks = 6

        init(edge: VerticalEdge) {
            self.edge = edge
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            label.text = "ا"
            label.textColor = .clear
            // Not a letter to read, at the top and the foot of every page.
            accessibilityElementsHidden = true
            label.isAccessibilityElement = false
            label.accessibilityLabel = ""
            addSubview(label)
            request.edge = edge == .top ? .top : .bottom
            addInteraction(request)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a storyboard") }

        override func layoutSubviews() {
            super.layoutSubviews()
            label.frame = bounds
            guard window != nil, request.scrollView?.window == nil || !lies(over: request.scrollView) else { return }
            guard let page = scrollUnder(), lies(over: page) else {
                if looks > 0 {
                    looks -= 1
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.setNeedsLayout() }
                }
                return
            }
            looks = 6
            request.scrollView = page
            if edge == .top { request.scrollView?.topEdgeEffect.style = .soft } else { request.scrollView?.bottomEdgeEffect.style = .soft }
        }

        /// The page this lies over: the nearest view that scrolls up and down, right under this. Never the next best
        /// one if that isn't in its place yet: the mushaf's next page waits unseen over the one being read, and this
        /// would have held on to the wrong one.
        private func scrollUnder() -> UIScrollView? {
            var around = superview
            while let view = around {
                var found: [UIScrollView] = []
                _ = collect(in: view, &found)
                if let own = found.last { return own }
                around = view.superview
            }
            return nil
        }

        private func lies(over scroll: UIScrollView?) -> Bool {
            guard let scroll, let window, scroll.window === window else { return false }
            let mine = convert(bounds, to: window), its = scroll.convert(scroll.bounds, to: window)
            return abs(mine.midX - its.midX) < 2 && its.height > 200
        }

        /// The scroll views drawn before this one, back to front; false once this one is reached.
        private func collect(in view: UIView, _ found: inout [UIScrollView]) -> Bool {
            if view === self { return false }
            if let scroll = view as? UIScrollView, scroll.contentSize.width <= scroll.bounds.width + 1 {
                found.append(scroll)
                return true
            }
            for next in view.subviews where !collect(in: next, &found) { return false }
            return true
        }
    }
}
