import SwiftUI
import UIKit
import WirdCore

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

    /// A tab's scroll view without a navigation bar: once its content scrolls up, a soft frost
    /// gathers under the status bar so the clock never sits on a card's words (Apple's edge effect
    /// only shows under bars, and Home, the family and the lock have none). At rest it's gone, so
    /// the painting's sky runs clear to the top. Put it on the ScrollView itself.
    func statusBarScrim() -> some View { modifier(StatusBarScrim()) }

    /// The tab bar shrinks while you scroll down a long page and comes back when you scroll up.
    @ViewBuilder
    func tabBarShrinksOnScroll(enabled: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(enabled ? .onScrollDown : .never)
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
    func zooms(from id: String, in namespace: Namespace.ID) -> some View {
        modifier(ZoomFrom(id: id, namespace: namespace))
    }
}

/// The zoom flies a whole page across the screen out of a small button; with Reduce Motion on,
/// the page arrives the standard way instead.
struct ZoomFrom: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else if #available(iOS 18.0, *) {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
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

/// The backdrop of a screen with a painting (owner, 16 Dec 2026: "make everything take the glassy
/// look, something like Revolut, while keeping the core identity"): the house's sky at this very
/// hour, as a clean gradient of its light (orange at Asr, lilac at dawn, deep blue at night),
/// continuing the painting's own sky down the screen, with frosted glass cards over it. Only where
/// there is a painting: alone, the wash read as bland peach (owner, 20 Dec 2026, who picked the
/// plain page for every other screen from a side-by-side). Use `skyBackdrop()`, which also turns
/// the screen's cards to glass; every other screen stands on `PlainPage`.
struct SkyBackdrop: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    /// A fixed light by day (night stays Isha), for a painting at a fixed hour (onboarding's
    /// welcome is at Asr), so the wash continues it.
    var dayFrame: SkyFrame? = nil

    var body: some View {
        let night = scheme == .dark
        let real = model.skyMoment(system: scheme)
        // The real hour when its light agrees with the screen's theme; otherwise a still frame in
        // the theme (light text must never sit on a pale sky, or dark text on the night).
        let fixed: SkyMoment? = dayFrame.map { .still(night ? .isha : $0) }
        let moment = fixed ?? (real.dominant.isDark == night ? real : .still(night ? .isha : .dhuhr))
        // Each prayer's light, stretched to the screen and blended between neighbouring prayers as
        // the house is (scripts/build_backdrops.py; nothing is blurred on the phone). At night: the
        // painting's own colours falling to dark. By day: luminous at the top, deeper towards the
        // bottom, with a fine grain, never fading to cream (owner, 17 Dec 2026: the day gradient
        // read cheap beside the immersive night).
        Color.clear
            .overlay {
                ZStack {
                    wash(moment.from, night: night)
                    wash(moment.to, night: night).opacity(moment.mix)
                }
            }
            .clipped()
            .overlay {
                if !night {
                    // Mask first, then blend: a mask after the blend mode flattens the grain into
                    // its own layer, where it blends with nothing and lies over the sky as grey.
                    Image("grain").resizable(resizingMode: .tile)
                        .mask(LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.4)], startPoint: .top, endPoint: .bottom))
                        .blendMode(.overlay)
                }
            }
            .overlay {
                if night {
                    // At night the foot of the screen settles into the page: calm under the tab bar
                    // and the main action, whatever the hour's colour. The day's own washes already
                    // deepen there, so the cards and the gold button stand off them.
                    ZStack {
                        Color(hex: 0x070C16).opacity(0.28)
                        LinearGradient(stops: [.init(color: Palette.night.opacity(0), location: 0.5),
                                               .init(color: Palette.night.opacity(0.7), location: 0.9),
                                               .init(color: Palette.night.opacity(0.8), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                }
            }
            .animation(.easeInOut(duration: 1.5), value: moment)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func wash(_ frame: SkyFrame, night: Bool) -> some View {
        Image(night ? "backdrop-\(frame.rawValue)" : "backdrop-day-\(frame.rawValue)")
            .resizable().interpolation(.high).scaledToFill()
    }
}

/// The app's card. On the plain page (most screens): opaque, white by day and the night's ink after
/// Maghrib, with a soft shadow by day and no rim. Over a painting's sky (`skyBackdrop()`): frosted
/// glass, a standard material with a little milk and a bright rim that catches the light along its
/// top; content, so a material, not Liquid Glass (glass controls sit on it without glass on
/// glass). `tint` colours the card (the reader's teal card, a chosen option's saffron).
struct FrostedCard: ViewModifier {
    var radius: CGFloat = Metrics.cardRadius
    var tint: Color? = nil
    @Environment(\.skySurface) private var sky
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if !sky {
            content
                .background {
                    ZStack {
                        shape.fill(scheme == .dark ? Palette.plainCardNight : Color.white)
                        if let tint { shape.fill(tint) }
                    }
                    .shadow(color: Color(hex: 0x5A4220).opacity(scheme == .dark ? 0 : 0.07), radius: 10, y: 3)
                }
        } else {
            frosted(content, shape: shape)
        }
    }

    private func frosted(_ content: Content, shape: RoundedRectangle) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(tint ?? Palette.frost)
                }
            }
            .overlay(shape.strokeBorder(LinearGradient(colors: [Palette.rimTop, Palette.rimBottom],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}

extension View {
    func frosted(radius: CGFloat = Metrics.cardRadius, tint: Color? = nil) -> some View {
        modifier(FrostedCard(radius: radius, tint: tint))
    }
}

/// A pane of glass over a small painting (the prayers' skies): the painting is clipped to the tile
/// and a bright rim catches the light along its top-left edge, fainter round to the bottom-right,
/// with a soft sheen just inside, like the edge of an iOS 26 icon (owner, 17 Dec 2026: "these
/// illustration cards, the glass ring over them"). Put it after any fade, so the glass stays clear
/// over a painting that isn't lit yet.
struct GlassRim: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .clipShape(shape)
            .overlay {
                ZStack {
                    shape.strokeBorder(Color.white.opacity(0.3), lineWidth: 3)
                        .blur(radius: 2)
                        .clipShape(shape)
                    shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.9), location: 0),
                                                              .init(color: .white.opacity(0.22), location: 0.42),
                                                              .init(color: .white.opacity(0.12), location: 0.62),
                                                              .init(color: .white.opacity(0.5), location: 1)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing),
                                       lineWidth: 1)
                }
                .allowsHitTesting(false)
            }
    }
}

extension View {
    func glassRim(radius: CGFloat) -> some View { modifier(GlassRim(radius: radius)) }
}

/// Soft depth for content cards by day (they lie on the page; nothing about them says "press").
/// At night a card stands out by its lighter face, so there's no shadow.
struct CardShadow: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.shadow(color: Color(hex: 0x5A4220).opacity(scheme == .dark ? 0 : 0.08), radius: 14, y: 5)
    }
}


/// The page of every screen without a painting (owner, 20 Dec 2026, choosing from a side-by-side
/// of the sky wash, a painted band and this: "C", and "you don't gotta shove a painting into every
/// screen"): one solid warm paper by day, the night's ink after Maghrib, with opaque cards on it.
/// `dark` forces the night or the day (the mushaf follows its own page theme).
struct PlainPage: View {
    @Environment(\.colorScheme) private var scheme
    var dark: Bool? = nil

    var body: some View {
        ((dark ?? (scheme == .dark)) ? Palette.plainPageNight : Palette.plainPage)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// True under a screen with a painting (`skyBackdrop()`): its cards are frosted glass over the sky.
/// Everywhere else (the default) cards are opaque on `PlainPage`. Sheets reset it (`paperSheet`).
private struct SkySurfaceKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var skySurface: Bool {
        get { self[SkySurfaceKey.self] }
        set { self[SkySurfaceKey.self] = newValue }
    }
}

extension View {
    /// A screen with a painting: the hour's sky behind it, continuing the painting's sky, and
    /// frosted glass cards. Put it before the screen's `.sheet`s; they stand on the plain page.
    func skyBackdrop(dayFrame: SkyFrame? = nil) -> some View {
        background(SkyBackdrop(dayFrame: dayFrame)).environment(\.skySurface, true)
    }

    /// Every screen without a painting: the solid page (`PlainPage`).
    func plainPage(dark: Bool? = nil) -> some View {
        background(PlainPage(dark: dark))
    }
}

private struct StatusBarScrim: ViewModifier {
    @State private var scrolled = false

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 18.0, *) {
                content.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 8 } action: { _, now in
                    scrolled = now
                }
            } else {
                // No scroll geometry before iOS 18: the frost stays (over a calm sky it barely shows).
                content.onAppear { scrolled = true }
            }
        }
        .overlay(alignment: .top) {
            // The status bar's height from the window: a GeometryReader in this overlay read 0 under
            // a scroll view that ignores the top safe area, so the frost was 8 pt tall (r124).
            Rectangle().fill(.ultraThinMaterial)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.5),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: Self.statusBarHeight + 8)
                .opacity(scrolled ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: scrolled)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private static var statusBarHeight: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.keyWindow?.safeAreaInsets.top ?? scene?.windows.first?.safeAreaInsets.top ?? 47
    }
}
