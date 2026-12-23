import SwiftUI

/// Where words go out of sight under a bar: out of focus first, then into the page, which stands alone under the bar
/// itself (owner, 24 Dec 2026: "a blur effect instead of the shadow, I think iOS apps do that nowadays"). A fade
/// alone left the halves of letters floating along the bar. iOS 26's own edge effect can't be asked for this: it
/// shows only where a bar holds something, moves the words when that bar goes, and leaves the clock on top of them.
/// Lay it over the scroll view, against `edge`; it runs on past the edge by itself.
struct SoftEdge: View {
    let edge: VerticalEdge
    /// The night page or the day's.
    let dark: Bool
    /// How deep the page stands alone, and how far the words take to come clear of it.
    let solid: CGFloat
    var tail: CGFloat = 52
    @Environment(\.accessibilityReduceTransparency) private var plain

    var body: some View {
        let page = dark ? Palette.night : Palette.plainPage
        let away: UnitPoint = edge == .top ? .top : .bottom, near: UnitPoint = edge == .top ? .bottom : .top
        let bar = page.frame(height: solid + Self.beyond).padding(edge == .top ? .top : .bottom, -Self.beyond)
        // With Reduce Transparency iOS would paint the blur as a grey band: the page's own fade does.
        let words = Group { if plain { Color.clear } else { Blur(edge: edge, dark: dark) } }
            .overlay {
                LinearGradient(stops: [.init(color: page, location: 0), .init(color: page.opacity(0.84), location: 0.25),
                                       .init(color: page.opacity(0.5), location: 0.5), .init(color: page.opacity(0.16), location: 0.75),
                                       .init(color: page.opacity(0), location: 1)], startPoint: away, endPoint: near)
            }
            .frame(height: tail)
        VStack(spacing: 0) {
            if edge == .top { bar; words } else { words; bar }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Past the screen's own edge, wherever it's moved to.
    private static let beyond: CGFloat = 120
}

/// Out of focus little by little: a light blur along the whole strip, a deeper one over the half nearer the bar.
/// (SwiftUI's materials have one strength, far too deep here: they turn a line into a grey band.)
private struct Blur: UIViewRepresentable {
    let edge: VerticalEdge
    let dark: Bool

    func makeUIView(context: Context) -> Strip { Strip(edge: edge, dark: dark) }
    func updateUIView(_ strip: Strip, context: Context) { strip.dark = dark }

    final class Strip: UIView {
        private struct Layer {
            let glass = UIVisualEffectView(effect: nil)
            let mask = Fade()
            /// How much of the system's blur.
            let strength: CGFloat
        }

        var dark: Bool { didSet { if dark != oldValue { focus() } } }
        private let layers: [Layer]
        /// Each blur, held partway to full strength: the only way UIKit offers a lighter one.
        private var held: [UIViewPropertyAnimator] = []

        init(edge: VerticalEdge, dark: Bool) {
            self.dark = dark
            layers = [Layer(strength: 0.1), Layer(strength: 0.3)]
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            for (layer, start) in zip(layers, [0.55, 0.15]) {
                layer.mask.fades(from: edge, start: start, end: start + 0.45)
                layer.glass.mask = layer.mask
                addSubview(layer.glass)
            }
            // iOS finishes whatever is held partway while the app is away.
            NotificationCenter.default.addObserver(self, selector: #selector(focus), name: UIApplication.willEnterForegroundNotification, object: nil)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a storyboard") }

        override func layoutSubviews() {
            super.layoutSubviews()
            for layer in layers {
                layer.glass.frame = bounds
                layer.mask.frame = layer.glass.bounds
            }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            focus()
        }

        @objc private func focus() {
            // One that is held has to be stopped before it is let go of.
            held.forEach { $0.stopAnimation(true) }
            held = []
            guard window != nil else { return }
            let effect = UIBlurEffect(style: dark ? .dark : .light)
            held = layers.map { layer in
                layer.glass.effect = nil
                let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [glass = layer.glass] in glass.effect = effect }
                animator.pausesOnCompletion = true
                animator.fractionComplete = layer.strength
                return animator
            }
        }
    }

    /// Whole at the bar, gone towards the words.
    final class Fade: UIView {
        override class var layerClass: AnyClass { CAGradientLayer.self }

        func fades(from edge: VerticalEdge, start: Double, end: Double) {
            guard let fade = layer as? CAGradientLayer else { return }
            fade.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
            fade.locations = [0, NSNumber(value: start), NSNumber(value: end)]
            fade.startPoint = CGPoint(x: 0.5, y: edge == .top ? 0 : 1)
            fade.endPoint = CGPoint(x: 0.5, y: edge == .top ? 1 : 0)
        }
    }
}
