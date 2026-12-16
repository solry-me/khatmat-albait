import SwiftUI

// Liquid Glass (design/GLASS.md, Dec 2026). The app has two layers, after Apple's design system:
// - the content layer: the paintings, the cards, the words and the progress. This is where the
//   app's character lives (the house in the light of the hour, the colours of a Najdi door);
// - the control layer: the tab bar, the buttons in a screen's corners, and the one main action.
//   These float on Apple's Liquid Glass over the content, which shows and bends through them.
// Glass is only for controls, never for content, and never glass on glass. On iOS 17 and 18,
// where there is no Liquid Glass, the same controls sit on a frosted material.

extension View {
    /// A control's glass, in `shape`: Liquid Glass on iOS 26, a frosted material before it.
    /// `tint` stains the glass for the one main action or a choice that's on (saffron); everything
    /// else is clear. `interactive` makes it flex and light up under the finger.
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = true) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            self.background {
                if let tint {
                    shape.fill(tint)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
            }
            .overlay(shape.stroke(Color.white.opacity(0.35), lineWidth: 0.75))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        }
    }

    /// The screen's top edge as content scrolls under its floating controls: Apple's soft scroll
    /// edge effect on iOS 26 (nothing before it).
    @ViewBuilder
    func softTopEdge() -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }

    /// The tab bar shrinks while you scroll down a long page and comes back when you scroll up.
    @ViewBuilder
    func tabBarShrinksOnScroll() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

extension View {
    /// The control a sheet or full-screen page grows out of (iOS 18+): with `zooms(from:in:)` on
    /// the page, it opens by zooming out of this control and shrinks back into it when closed, so
    /// you see where it came from (Apple: "sheets can morph directly out of the buttons that
    /// present them").
    @ViewBuilder
    func zoomSource(_ id: String, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// A sheet or full-screen page that grows out of the control marked `zoomSource(id, in:)`.
    @ViewBuilder
    func zooms(from id: String, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

extension View {
    /// The screen's main action floating at the bottom, above the tab bar, in the control layer
    /// (Apple's floating actions, as in Maps and Fitness): content scrolls under it, softened by the
    /// scroll edge effect on iOS 26.
    @ViewBuilder
    func floatingAction<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        if #available(iOS 26.0, *) {
            self.safeAreaBar(edge: .bottom) { content() }
        } else {
            self.safeAreaInset(edge: .bottom) { content() }
        }
    }
}

/// Glass controls that sit together (the header's streak and settings, a row of choices) render
/// as one: they share their light, and blend or morph into each other when they move.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

/// A round glass button in a screen's corner (settings, back): an ink glyph on clear glass.
struct GlassIconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 46
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .frame(width: size, height: size)
                .contentShape(Circle())
                .glassSurface(in: Circle())
        }
        .buttonStyle(GlassPressStyle())
        .accessibilityLabel(label)
    }
}

/// The press of a glass control: on iOS 26 the glass itself answers the finger (it flexes and
/// lights up), so the label stays put; before it, a small give.
struct GlassPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        if #available(iOS 26.0, *) {
            configuration.label
        } else {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
        }
    }
}

/// Soft depth for content cards by day (they lie on the page; nothing about them says "press").
/// At night a card stands out by its lighter face, so there's no shadow.
struct CardShadow: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.shadow(color: Color(hex: 0x5A4220).opacity(scheme == .dark ? 0 : 0.08), radius: 14, y: 5)
    }
}
