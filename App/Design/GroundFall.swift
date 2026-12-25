import SwiftUI
import WirdCore

/// The ground under a painting, carried on down the screen until it is the page. It belongs to the picture: it starts
/// where the painting's own foot melts away and scrolls with it. It starts in the painting's colours across its whole
/// width (`GroundTone.ground`): where the floor is lamplit the light goes on, and where it is dark it stays dark. (In
/// colours of its own, or in one, a line showed where the painting stopped.)
struct GroundFall: View {
    let painting: GroundTone.Painting
    let moment: SkyMoment
    /// How far down the painting its foot starts to fade: solid ground above, the fall below.
    let from: CGFloat
    /// The fall's length: about half a screen, so it ends near the main button.
    static let usual: CGFloat = 430
    var reach: CGFloat = GroundFall.usual
    /// On a screen that scrolls: how much of the scroll the scene stays behind by (`Depth`). Nil where nothing scrolls.
    var lag: CGFloat?

    var body: some View {
        let dark = moment.dominant.isDark, from = from, lag = lag
        let across = LinearGradient(colors: GroundTone.ground(painting, at: moment).map { Color($0) }, startPoint: .leading, endPoint: .trailing)
        // It leaves with the painting until its solid ground has gone by; then it stays at the top of
        // the screen, a little paler, so a scrolled page keeps the hour's light and never goes flat. Worked out as
        // the frame is drawn, so nothing here is made again for a scroll.
        // Nothing until the painting has its size: on the very first layout pass it has none, and the
        // ground would show alone where the picture is about to be.
        if from > 60 {
        ZStack(alignment: .top) {
        VStack(spacing: 0) {
            across.frame(height: max(0, from))
            across.mask(LinearGradient(stops: Self.fades(dark), startPoint: .top, endPoint: .bottom))
                .overlay { GroundPools(painting: painting, moment: moment) }
                .frame(height: reach)
                .breathes()
        }
        // The painting's own strokes run on down over the colour and die away in it: flat from the painting's last row,
        // the join showed however well the colours met.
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
        .visualEffect { scene, place in scene.offset(y: Depth.ground(place, from: from, lag: lag).shift) }
        (dark ? Palette.night : Palette.plainPage).frame(height: from + reach)
            .visualEffect { veil, place in
                let ground = Depth.ground(place, from: from, lag: lag)
                return veil.offset(y: ground.shift).opacity(0.4 * min(1, ground.past / 260))
            }
        }
        .animation(.easeInOut(duration: 1.5), value: moment)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        }
    }

    /// What is left of the ground on its way down, until it is all page.
    static func fades(_ dark: Bool) -> [Gradient.Stop] {
        (0...15).map { i in
            let t = Double(i) / 15
            return .init(color: .black.opacity(1 - GroundTone.share(at: t, dark: dark)), location: t)
        }
    }
}

/// The depth of a painted screen: the painting stands further away than the cards, so it goes by more slowly and they
/// come up over it, and what lies over its sky goes first. Pulled down, or with Reduce Motion, all of it moves as one.
enum Depth {
    /// How much of a scroll the painting stays behind by: nothing with Reduce Motion.
    static func lag(_ reduceMotion: Bool) -> CGFloat { reduceMotion ? 0 : 0.36 }

    /// How far the screen has been scrolled, for a view that stands at its very top.
    static func scrolled(_ place: GeometryProxy) -> CGFloat { max(0, -place.frame(in: .scrollView).minY) }

    /// How far the ground moves with the page's scroll, and how far its painting has gone by.
    static func ground(_ place: GeometryProxy, from: CGFloat, lag: CGFloat?) -> (shift: CGFloat, past: CGFloat) {
        guard let lag else { return (0, 0) }
        let s = scrolled(place), past = max(0, s * (1 - lag) - from)
        return (s * lag + past, past)
    }
}

@MainActor
extension PaneLight {
    private static var known: [GroundTone.Painting: (moment: SkyMoment, shade: Double)] = [:]

    /// `shade`, worked out once for each hour: it is asked for again and again as a page scrolls.
    static func shadeNow(_ painting: GroundTone.Painting, at moment: SkyMoment) -> Double {
        if let last = known[painting], last.moment == moment { return last.shade }
        let now = shade(painting, at: moment)
        known[painting] = (moment, now)
        return now
    }
}

/// The cards are only light over what is behind them (`PaneLight`), so that is what gives way to the page for their words:
/// a bright floor falls into shade where they begin, and the more of the painting they cover, the more all of it goes. Laid
/// over the painting and the ground under it, so that no join between them shows.
struct GivesWay: View {
    let painting: GroundTone.Painting
    let moment: SkyMoment
    /// As in `GroundFall`.
    let from: CGFloat
    let lag: CGFloat

    static func most(dark: Bool) -> Double { dark ? 0.7 : 0.42 }
    /// How far the page is scrolled when it is all there. Sooner at night, when a lit door is behind the cards.
    static func over(dark: Bool) -> CGFloat { dark ? 100 : 180 }
    /// How far over the painting's foot the shade begins.
    private static let rise: CGFloat = 90

    var body: some View {
        let dark = moment.dominant.isDark, page = dark ? Palette.night : Palette.plainPage, shade = PaneLight.shadeNow(painting, at: moment)
        let most = Self.most(dark: dark), over = Self.over(dark: dark), from = from, lag = lag
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                page.frame(height: max(0, from))
                page.mask(LinearGradient(stops: GroundFall.fades(dark), startPoint: .top, endPoint: .bottom)).frame(height: GroundFall.usual)
            }
            .visualEffect { veil, place in veil.opacity(lag > 0 ? most * min(1, Depth.scrolled(place) / over) : 0) }
            if shade > 0, from > Self.rise {
                VStack(spacing: 0) {
                    LinearGradient(colors: [page.opacity(0), page], startPoint: .top, endPoint: .bottom).frame(height: Self.rise)
                    page.frame(height: GroundFall.usual)
                }
                .padding(.top, from - Self.rise)
                .opacity(shade)
            }
        }
        .visualEffect { all, place in all.offset(y: Depth.ground(place, from: from, lag: lag).shift) }
    }
}

extension View {
    /// A painting's foot gives way to what goes on under it (`GroundFall`): whole down to one part of its height, gone by
    /// the other.
    func meltsAway(from whole: CGFloat, to gone: CGFloat = 1) -> some View {
        mask(LinearGradient(stops: [.init(color: .black, location: whole), .init(color: .clear, location: gone)],
                            startPoint: .top, endPoint: .bottom))
    }

    /// A painting at the top of a scrolling screen: further away.
    func farAway(lag: CGFloat) -> some View {
        visualEffect { scene, place in scene.offset(y: Depth.scrolled(place) * lag) }
    }

    /// What lies over a painting's sky (the date, the family's name): nearest, it goes first. `rest`: where its top stands
    /// before any scroll.
    func nearest(rest: CGFloat, lag: CGFloat) -> some View {
        visualEffect { row, place in row.offset(y: lag > 0 ? -0.14 * max(0, rest - place.frame(in: .scrollView).minY) : 0) }
    }
}

/// What goes on above a painting when its page is pulled down past the top: its own sky, or the majlis's ceiling, in
/// one colour without an end. Lay it over the scene; it stands above the top, and comes down over the painting's edge a
/// little way so that no join shows.
///
/// One colour, not more painting: the painting enlarged looks wrong, and its sky turned over ran out into black on a
/// long pull.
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
    /// The light goes down and comes back up, slowly, for as long as it is on screen. It stretches from its top edge,
    /// so the join with what stands above never moves, and it ends on the page's own colour however far it reaches.
    /// Still with Reduce Motion and in Low Power Mode.
    func breathes() -> some View { modifier(Breathing()) }
}

/// By the clock, never by an animation that repeats: SwiftUI gives such an animation every other change made while it
/// begins, and the page finding its place was one. On a phone this strip alone, of all the page, stood 35 points to the left
/// and 16 low, with a hard edge. No simulator showed it, so `check_refs.py` is what keeps such an animation out.
private struct Breathing: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    private static let long = 1.24, short = 0.92
    /// Down and back up, in seconds.
    private static let breath = 10.4

    func body(content: Content) -> some View {
        if reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled || ScreenshotMode.still {
            // "home-breath": the light at its longest, held for a screenshot.
            content.scaleEffect(x: 1, y: ScreenshotMode.screen?.hasSuffix("-breath") == true ? Self.long : 1, anchor: .top)
        } else {
            // Not under Control Centre, where the page is still seen: held there, the light leapt to the clock's place after.
            TimelineView(.animation(minimumInterval: 1 / 30, paused: scenePhase == .background)) { time in
                let turn = time.date.timeIntervalSinceReferenceDate / Self.breath * 2 * .pi
                content.scaleEffect(x: 1, y: (Self.long + Self.short) / 2 - (Self.long - Self.short) / 2 * cos(turn), anchor: .top)
            }
        }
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
