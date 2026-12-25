import SwiftUI
import UIKit
import WirdCore

// Liquid Glass (design/GLASS.md, Dec 2026). The app has two layers, after Apple's design system:
// - the content layer: the paintings, the cards, the words and the progress. This is where the
//   app's character lives (the house in the light of the hour, the colours of a Najdi door);
// - the control layer: the tab bar, the buttons in a screen's corners, and the one main action.
//   These float on Apple's Liquid Glass over the content, which shows and bends through them.
// Glass is only for controls, never for content, and never glass on glass. On iOS 18,
// where there is no Liquid Glass, the same controls sit on a frosted material.

extension View {
    /// A control's glass, in `shape`: Liquid Glass on iOS 26, a frosted material before it.
    /// `tint` stains the glass for the one main action or a choice that's on (saffron); everything
    /// else is clear. It flexes and lights up under the finger.
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.tint(tint).interactive(), in: shape)
        } else {
            self.background {
                if let tint {
                    shape.fill(tint)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
            }
            .overlay(ControlRim(shape: shape))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        }
    }

    /// A tab's scroll view without a navigation bar: once its content scrolls up, the sky (or the page)
    /// stands alone under the status bar so the clock never sits on a card's words (Apple's edge effect
    /// only shows under bars, and Home, the family and the lock have none). At rest it's gone, so
    /// the painting's sky runs clear to the top. Put it on the ScrollView itself.
    /// `top`: the painting there, if the screen begins with one.
    func statusBarScrim(_ top: ScreenTop? = nil) -> some View { modifier(StatusBarScrim(top: top)) }

    /// The same at the foot: what scrolls down to the tab bar melts into the page above it, so the
    /// tabs always stand on a clean page. Faces and verses showed through the glass and below it.
    /// Put it on the ScrollView, under `floatingAction`. `dark` for a page with a theme of its own.
    /// `blurs`: the mushaf (`SoftEdge.blurs`).
    func tabBarScrim(dark: Bool? = nil, hidden: Bool = false, blurs: Bool = false) -> some View {
        modifier(TabBarScrim(dark: dark, hidden: hidden, blurs: blurs))
    }
}

/// A control's rim before iOS 26. Increase Contrast makes it an outline, which Liquid Glass draws by itself.
private struct ControlRim<S: Shape>: View {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let firm = contrast == .increased
        shape.stroke(firm ? Palette.controlEdge : Color.white.opacity(0.35), lineWidth: firm ? 1.5 : 0.75)
    }
}

extension View {
    /// The control a sheet or full-screen page grows out of: with `zooms(from:in:)` on
    /// the page, it opens by zooming out of this control and shrinks back into it when closed, so
    /// you see where it came from (Apple: "sheets can morph directly out of the buttons that
    /// present them").
    func zoomSource(_ id: String, in namespace: Namespace.ID) -> some View {
        matchedTransitionSource(id: id, in: namespace)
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
        } else {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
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

/// The app's card. On the plain page (most screens): opaque, white by day and the night's ink after Maghrib, with a
/// soft shadow by day and no rim. On a painted screen (`paintedPage()`): a clear pane with light along its edge and no
/// blur, so the hour's colours come through: a little milk by day, and at night the hour's own light on it
/// (`NightPane`). Not a material: at night one turns any sky behind it the same grey. Content, so not Liquid Glass
/// either: glass controls sit on it.
///
/// `tint` colours the card (the reader's teal card, a chosen option's saffron). With Reduce Transparency on, every card
/// is opaque.
struct FrostedCard: ViewModifier {
    var radius: CGFloat = Metrics.cardRadius
    var tint: Color? = nil
    @Environment(\.skySurface) private var painted
    @Environment(\.nightPane) private var night
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous), dark = scheme == .dark
        if !painted || opaque {
            content
                .background {
                    ZStack {
                        shape.fill(dark ? Palette.plainCardNight : Color.white)
                        if let tint { shape.fill(tint) }
                    }
                    .shadow(color: Color(hex: 0x5A4220).opacity(dark ? 0 : 0.07), radius: 10, y: 3)
                }
        } else {
            content
                .background {
                    ZStack {
                        if !dark { shade(shape) } else { shape.fill(Color(night.smoke).opacity(night.share)) }
                        if let tint { shape.fill(tint) } else if dark { light(shape) } else { shape.fill(Palette.frost) }
                    }
                }
                .overlay { GlassEdge(radius: radius) }
        }
    }

    /// The night's light on the pane: the ground's two sides, and paler along its top.
    private func light(_ shape: RoundedRectangle) -> some View {
        let left = Color(night.left), right = Color(night.right), side = NightPane.side, middle = NightPane.middle
        return ZStack {
            shape.fill(LinearGradient(stops: [.init(color: left.opacity(side), location: 0), .init(color: left.opacity(middle), location: 0.42),
                                              .init(color: right.opacity(middle), location: 0.62), .init(color: right.opacity(side * 0.9), location: 1)],
                                      startPoint: UnitPoint(x: 0, y: 0.35), endPoint: UnitPoint(x: 1, y: 0.65)))
            shape.fill(LinearGradient(stops: [.init(color: .white.opacity(NightPane.sheen), location: 0), .init(color: .white.opacity(0), location: 0.46)],
                                      startPoint: .top, endPoint: .bottom))
        }
        // The painting's left is left, in an Arabic layout too.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The pane's shadow by day, only outside it: seen through the pane it would grey it.
    private func shade(_ shape: RoundedRectangle) -> some View {
        shape.fill(Color.white)
            .shadow(color: Color(hex: 0x5A4220).opacity(0.13), radius: 14, y: 6)
            .mask { Around(radius: radius).fill(style: FillStyle(eoFill: true)) }
    }

    private struct Around: Shape {
        let radius: CGFloat
        func path(in rect: CGRect) -> Path {
            var path = Path(rect.insetBy(dx: -44, dy: -44))
            path.addPath(RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect))
            return path
        }
    }
}

/// The light along a pane's edge, with a soft glow just inside. By day bright at the top and fainter down the sides; at
/// night it catches the light at two opposite corners, as the prayers' tiles do (`GlassRim`), and nearly goes between
/// them: as bright all the way round, a dark card looked like a wireframe.
struct GlassEdge: View {
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let line = scheme == .dark
            ? LinearGradient(stops: [.init(color: Palette.rimCorner.opacity(0.6), location: 0), .init(color: Palette.rimCorner.opacity(0.17), location: 0.3),
                                     .init(color: Palette.rimCorner.opacity(0.1), location: 0.64), .init(color: Palette.rimCorner.opacity(0.36), location: 1)],
                             startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [Palette.rimTop, Palette.rimBottom], startPoint: .top, endPoint: .bottom)
        ZStack {
            shape.strokeBorder(Palette.rimGlow, lineWidth: 5)
            shape.strokeBorder(Palette.rimGlow, lineWidth: 2.5)
            shape.strokeBorder(line, lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    func frosted(radius: CGFloat = Metrics.cardRadius, tint: Color? = nil) -> some View {
        modifier(FrostedCard(radius: radius, tint: tint))
    }
}

/// A pane of glass over a small painting (the prayers' skies): the painting is clipped to the tile and a bright rim
/// catches the light along its top-left edge, fainter round to the bottom-right, with a soft sheen just inside, like
/// the edge of an iOS 26 icon. Put it after any fade, so the glass stays clear over a painting that isn't lit yet.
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


/// The page of every screen without a painting: one solid warm paper by day, the night's ink after Maghrib, with opaque
/// cards on it. `dark` forces the night or the day (the mushaf follows its own page theme).
struct PlainPage: View {
    @Environment(\.colorScheme) private var scheme
    var dark: Bool? = nil

    var body: some View {
        ((dark ?? (scheme == .dark)) ? Palette.night : Palette.plainPage)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// True under a screen with a painting (`paintedPage()`): its cards are frosted glass over the sky.
/// Everywhere else (the default) cards are opaque on `PlainPage`. Sheets reset it (`paperSheet`).
private struct SkySurfaceKey: EnvironmentKey { static let defaultValue = false }
/// What those cards are at night, over that painting at its hour.
private struct NightPaneKey: EnvironmentKey { static let defaultValue = NightPane.over(.house, at: .still(.isha)) }
extension EnvironmentValues {
    var nightPane: NightPane {
        get { self[NightPaneKey.self] }
        set { self[NightPaneKey.self] = newValue }
    }
    var skySurface: Bool {
        get { self[SkySurfaceKey.self] }
        set { self[SkySurfaceKey.self] = newValue }
    }
}

extension View {
    /// A screen with a painting: the same page, onto which the painting's own ground falls
    /// (`GroundFall`, inside the painting), and frosted cards that take its colour. Put it before the
    /// screen's `.sheet`s; they stand on the plain page.
    func paintedPage(_ painting: GroundTone.Painting, at moment: SkyMoment) -> some View {
        background(PlainPage()).panes(over: painting, at: moment)
    }

    /// Its cards are clear panes over this painting.
    func panes(over painting: GroundTone.Painting, at moment: SkyMoment) -> some View {
        environment(\.nightPane, .over(painting, at: moment)).environment(\.skySurface, true)
    }

    /// Every screen without a painting: the solid page (`PlainPage`).
    func plainPage(dark: Bool? = nil) -> some View {
        background(PlainPage(dark: dark))
    }
}

private struct TabBarScrim: ViewModifier {
    let dark: Bool?
    let hidden: Bool
    let blurs: Bool
    @Environment(\.colorScheme) private var scheme
    /// The page alone from just above the bar's top edge (about 80 pt with the home indicator, and on an
    /// SE): ended level with it, half a line of a verse still showed along the bar.
    private static let bar: CGFloat = 88

    func body(content: Content) -> some View {
        content.overlay {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                SoftEdge(edge: .bottom, dark: dark ?? (scheme == .dark), solid: Self.bar, blurs: blurs)
            }
            .ignoresSafeArea(edges: .bottom)
            // Down with the bar, whose movement it shares.
            .offset(y: hidden ? 160 : 0)
            .allowsHitTesting(false)
        }
    }
}

/// The painting at the top of a screen that scrolls: which one, its hour, and how far down its solid ground reaches.
struct ScreenTop {
    let painting: GroundTone.Painting
    let moment: SkyMoment
    let foot: CGFloat
    /// How much of the scroll the painting stays behind by (`Depth`).
    var lag: CGFloat = 0
}

/// Under the clock, in the painting's own colours: its sky (or ceiling) while the painting is at the top of the screen,
/// then the ground that stays there after it (`GroundFall`). Not a frosted strip: frost over a night sky is a pale grey
/// band.
private struct StatusBarScrim: ViewModifier {
    let top: ScreenTop?
    @State private var place = Place()
    @Environment(\.colorScheme) private var scheme

    /// Parts from 0 to 1, in twenty steps, so this is drawn again only now and then on the way.
    private struct Place: Equatable {
        var scrolled = false
        /// How far the painting's sky has given way to its ground, and the ground to the page.
        var ground = 0.0, pale = 0.0
        /// How far all of it has given way to the page (`GivesWay`).
        var veil = 0.0
    }

    func body(content: Content) -> some View {
        // The painting goes by more slowly than the page.
        let lag = top?.lag ?? 0, foot = (top?.foot ?? 0) / (1 - lag), bar = Self.statusBarHeight, height = bar + 24
        let over = GivesWay.over(dark: scheme == .dark)
        content.onScrollGeometryChange(for: Place.self) { g in
            let y = g.contentOffset.y + g.contentInsets.top
            func part(_ from: CGFloat, _ to: CGFloat) -> Double { (min(1, max(0, Double((y - from) / max(1, to - from)))) * 20).rounded() / 20 }
            return Place(scrolled: y > 8, ground: part(foot * 0.6, foot * 0.92), pale: part(foot, foot + 260 / (1 - lag)),
                         veil: lag > 0 ? part(0, over) : 0)
        } action: { _, now in
            place = now
        }
        .overlay(alignment: .top) {
            // The status bar's height is the window's: a GeometryReader in this overlay reads 0 under a scroll view
            // that ignores the top safe area.
            tone
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: bar * 0.86 / height),
                                             .init(color: .black.opacity(0.5), location: bar * 1.08 / height), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: height)
                .opacity(place.scrolled ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: place)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var tone: some View {
        let dark = scheme == .dark, page = dark ? Palette.night : Palette.plainPage
        if let top {
            ZStack {
                Color(GroundTone.above(top.painting, at: top.moment))
                    // The soft light behind the family's name by day (`CircleDetail`).
                    .overlay { if top.painting == .majlis, !dark { Color(hex: 0xFFFCF5).opacity(0.42) } }
                LinearGradient(colors: GroundTone.ground(top.painting, at: top.moment).map { Color($0) }, startPoint: .leading, endPoint: .trailing)
                    .overlay { page.opacity(0.4 * place.pale) }
                    .opacity(place.ground)
                page.opacity(GivesWay.most(dark: dark) * place.veil)
            }
            // The painting's left is left, in an Arabic layout too.
            .environment(\.layoutDirection, .leftToRight)
        } else {
            page
        }
    }

    private static var statusBarHeight: CGFloat {
        let scene = UIApplication.shared.windowScenes.first
        return scene?.keyWindow?.safeAreaInsets.top ?? scene?.windows.first?.safeAreaInsets.top ?? 47
    }
}
