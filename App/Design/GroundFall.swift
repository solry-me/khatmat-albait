import SwiftUI
import WirdCore

/// The ground under a painting, carried on down the screen until it is the page (owner, 23 Dec 2026).
/// It belongs to the picture: it starts where the painting's own foot melts away, in the colour the
/// painting stands on, and scrolls with it. It replaced a wash fixed behind the whole screen, whose
/// colours were its own, so the majlis floor stopped at a line and a paler peach began. It starts in the painting's
/// colours across its whole width (`GroundTone.ground`), so where the floor is lamplit the light goes on, and where it is
/// dark it stays dark.
struct GroundFall: View {
    let painting: GroundTone.Painting
    let moment: SkyMoment
    /// How far down the painting its foot starts to fade: solid ground above, the fall below.
    let from: CGFloat
    /// The fall's length: about half a screen, so it ends near the main button.
    var reach: CGFloat = 430
    /// How far the page is scrolled (a scrolling screen only).
    var scrolled: CGFloat = 0

    var body: some View {
        let dark = moment.dominant.isDark
        let across = LinearGradient(colors: GroundTone.ground(painting, at: moment).map { Color($0) }, startPoint: .leading, endPoint: .trailing)
        // It leaves with the painting until its solid ground has gone by; then it stays at the top of
        // the screen, a little paler, so a scrolled page keeps the hour's light and never goes flat.
        let past = max(0, scrolled - from)
        // Nothing until the painting has its size: on the very first layout pass it has none, and the
        // ground would show alone where the picture is about to be.
        if from > 60 {
        VStack(spacing: 0) {
            across.frame(height: max(0, from))
            across.mask(LinearGradient(stops: Self.fades(dark), startPoint: .top, endPoint: .bottom))
                .overlay { GroundPools(painting: painting, moment: moment, scrolled: scrolled) }
                .frame(height: reach)
                .breathes()
        }
        // The painting's own strokes run on down over the colour and die away in it: flat from the painting's last row,
        // the join showed however well the colours met (owner, 25 Dec 2026: "don't match the texture of the painting").
        .overlay(alignment: .top) {
            Image(painting == .majlis ? Art.groundFloor : Art.groundSand).resizable().aspectRatio(contentMode: .fit)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.86), location: 0.3),
                                             .init(color: .black.opacity(0.36), location: 0.62), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .blendMode(.softLight)
                .padding(.top, from - 20)
        }
        // The painting's left is left, in an Arabic layout too.
        .environment(\.layoutDirection, .leftToRight)
        .overlay { (dark ? Palette.night : Palette.plainPage).opacity(0.4 * min(1, past / 260)) }
        .offset(y: past)
        .animation(.easeInOut(duration: 1.5), value: moment)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        }
    }

    /// What is left of the ground on its way down, until it is all page.
    private static func fades(_ dark: Bool) -> [Gradient.Stop] {
        (0...15).map { i in
            let t = Double(i) / 15
            return .init(color: .black.opacity(1 - GroundTone.share(at: t, dark: dark)), location: t)
        }
    }
}

/// What goes on above a painting when its page is pulled down past the top: its own sky, or the majlis's ceiling, in
/// one colour without an end. Lay it over the scene; it stands above the top, and comes down over the painting's edge
/// a little way so that no join shows.
///
/// The paintings used to grow (owner, 24 Dec 2026: "instead make the sky extend past a little bit"), then their sky was
/// drawn once more, turned over; a long pull ran out of it into black, and by then the clouds had plainly been turned
/// over ("maybe a gradient will do").
struct SkyAbove: View {
    /// More than a page can be pulled (`pullsNoFurther`).
    static let height: CGFloat = 400
    var painting: GroundTone.Painting = .house
    let moment: SkyMoment
    /// How far it comes down over the painting.
    var melt: CGFloat = 56

    var body: some View {
        let tone = Color(GroundTone.above(painting, at: moment))
        VStack(spacing: 0) {
            // A little deeper the higher it goes, as skies are.
            tone.overlay { LinearGradient(colors: [.black.opacity(0.22), .black.opacity(0)], startPoint: UnitPoint(x: 0.5, y: 0.6), endPoint: .bottom) }
                .frame(height: Self.height)
            LinearGradient(stops: [.init(color: tone, location: 0), .init(color: tone.opacity(0.76), location: 0.3),
                                   .init(color: tone.opacity(0.24), location: 0.7), .init(color: tone.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: melt)
        }
        .padding(.top, -Self.height)
        .frame(maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// The light goes down and comes back up, slowly, for as long as it is on screen (owner, 23 Dec 2026:
    /// "a breathing effect where it goes down then up on the bottom slowly"). It stretches from its top edge,
    /// so the join with what stands above never moves, and it ends on the page's own colour however far it
    /// reaches. Still with Reduce Motion and in Low Power Mode.
    func breathes() -> some View { modifier(Breathing()) }
}

private struct Breathing: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var out = false
    private static let long: CGFloat = 1.24, short: CGFloat = 0.92

    func body(content: Content) -> some View {
        let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled || ScreenshotMode.still
        // "home-breath": the light at its longest, held for a screenshot.
        let held: CGFloat = ScreenshotMode.screen?.hasSuffix("-breath") == true ? Self.long : 1
        content
            .scaleEffect(x: 1, y: still ? held : (out ? Self.long : Self.short), anchor: .top)
            .animation(still ? nil : .easeInOut(duration: 5.2).repeatForever(autoreverses: true), value: out)
            .onAppear { if !still { out = true } }
    }
}

extension LinearGradient {
    /// From a painting's ground down to the page, by day or at night.
    init(from ground: Tone, dark: Bool) {
        let page = Tone(hex: dark ? Palette.nightHex : Palette.pageHex)
        self.init(stops: GroundTone.fall(from: ground, to: page, dark: dark).map { .init(color: Color($0.tone), location: $0.location) },
                  startPoint: .top, endPoint: .bottom)
    }
}

extension Color {
    init(_ tone: Tone) { self.init(red: tone.red, green: tone.green, blue: tone.blue) }
}
