import SwiftUI
import WirdCore

// The Today screen follows the real time of day. The big house painting blends through five
// frames, one per prayer, reaching each at its prayer's time (when it looks exactly like that
// prayer's pause card); the sun crosses on one path from right to left and the moon comes out
// after dusk. The phase of the frame that shows most sets the page
// colour and the light or night theme.

extension SkyPhase {
    var label: String {
        switch self {
        case .dawn: return "الفجر"
        case .day: return "النهار"
        case .golden: return "العصر"
        case .sunset: return "المغرب"
        case .night: return "الليل"
        }
    }

    var symbol: String {
        switch self {
        case .dawn: return "sun.horizon.fill"
        case .day: return "sun.max.fill"
        case .golden: return "sun.min.fill"
        case .sunset: return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    /// The page colour the painting's ground melts into (and the Today background).
    var page: Color {
        switch self {
        // The dark phases share the night page: surfaces are slate, never violet (DARK.md);
        // the painting's own colour stays in the painting.
        case .dawn: return Palette.night
        case .day: return Color(hex: 0xFBF4E6)
        case .golden: return Color(hex: 0xFBEAD0)
        case .sunset: return Palette.night
        case .night: return Palette.night       // = the night `paper`
        }
    }

    var hasStars: Bool { self == .night || self == .dawn }
}

extension AppModel {
    /// The phase the Today screen shows: the real sky, or day/night from the system appearance
    /// when the person turned that off.
    func skyPhase(system: ColorScheme) -> SkyPhase {
        timedSkyPhase ?? (system == .dark ? .night : .day)
    }

    /// Where the house painting is: the real sky, or a still day or night frame when the person
    /// turned that off.
    func skyMoment(system: ColorScheme) -> SkyMoment {
        if settings.skyFollowsTime, let times = prayerTimes { return SkyMoment.at(now, times: times) }
        return .still(system == .dark ? .isha : .dhuhr)
    }

    /// The phase from the real sky, or nil when Today follows the system appearance instead.
    var timedSkyPhase: SkyPhase? {
        guard settings.skyFollowsTime, let times = prayerTimes else { return nil }
        return SkyPhase.at(now, times: times)
    }
}

/// Twinkling stars in the empty sky band (night and dawn).
struct StarField: View {
    var dawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let stars: [(CGFloat, CGFloat, CGFloat, Double)] = (0..<34).map { i in
        // Deterministic scatter (no randomness between launches).
        let x = CGFloat((i * 73 + 17) % 100) / 100
        let y = CGFloat((i * 41 + 7) % 100) / 100
        let r = CGFloat(0.8 + Double((i * 29) % 10) / 7)
        return (x, y, r, Double(i) * 0.7)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                for (x, y, r, phase) in Self.stars where !(x > 0.3 && y > 0.22 && y < 0.8) || size.height < 120 {
                    // (Keeps the band behind the right-aligned greeting and date clear of stars.)
                    let twinkle = reduceMotion ? 0.8 : 0.35 + 0.65 * abs(sin(t * (0.6 + phase.truncatingRemainder(dividingBy: 1.3)) + phase))
                    let alpha = dawn ? twinkle * (1 - Double(y)) * 0.7 : twinkle
                    let rect = CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(alpha)))
                    if r > 1.8 {
                        ctx.fill(Path(ellipseIn: rect.insetBy(dx: -r * 1.6, dy: -r * 1.6)), with: .color(.white.opacity(alpha * 0.12)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The big house on Home in the light of the real hour (see SkyMoment), drawn by SkyPainting. The
/// ground melts into the page, and the day card stands on it. Stretches when the page is pulled down.
struct HouseScene: View {
    let moment: SkyMoment
    /// Today's reading is done: the main door stands open (the promise onboarding makes).
    var doorOpen = false
    /// At night, how many vent clusters are lit (today's reading in fifths); nil: as painted.
    var lights: Int? = nil

    /// Height below the status bar: the square painting minus a little of its sky (a touch taller
    /// than before, so the house fills the band that sat empty above the tab bar).
    static func height(width: CGFloat) -> CGFloat { width * 0.93 }
    /// How far the day card stands on the painting's ground.
    static let overlap: CGFloat = 44
    /// What the house gives up on days whose card has a season line (DayCard.hasSeasonLine). The
    /// square painting is bottom-aligned, so this scales it a few percent; nothing is cut off.
    static let seasonLineRoom: CGFloat = 28

    var body: some View {
        GeometryReader { g in
            let pull = max(0, g.frame(in: .scrollView).minY)
            SkyPainting(moment: moment, size: CGSize(width: g.size.width, height: g.size.height + pull), doorOpen: doorOpen, lights: lights)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.84),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .offset(y: -pull)
                .animation(.easeInOut(duration: 1.5), value: moment)
                .animation(.easeInOut(duration: 1.2), value: doorOpen)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The family tab's painting: inside the same house, its majlis, where the family's cushions wait
/// around the mushaf on its stand (their Qur'an circle). Painted in Home's language, so it is the
/// same world; it keeps Home's hour through the same five frames, the window showing the sky. The
/// floor melts into the page, and pulling the page down shows more of the ceiling.
struct MajlisScene: View {
    let moment: SkyMoment
    /// How far the cards below stand on the picture: the painting ends this far above the band's
    /// foot, so the gathering on the majlis floor sits just above the cards, not under them.
    var lift: CGFloat = HouseScene.overlap

    var body: some View {
        GeometryReader { g in
            let pull = max(0, g.frame(in: .scrollView).minY)
            let size = CGSize(width: g.size.width, height: g.size.height + pull)
            ZStack {
                painting(Art.majlis(moment.from), size: size)
                painting(Art.majlis(moment.to), size: size).opacity(moment.mix)
            }
            .compositingGroup()
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.9),
                                         .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .offset(y: -pull)
            .animation(.easeInOut(duration: 1.5), value: moment)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Bottom-aligned like Home's house, lifted by `lift`. The painting is laid out for this crop
    /// (gpt-brief-v28-majlis-inside.md): the build trims the plain floor below the rug, so the screen
    /// gives up only a little of the ceiling, and the beams stay over the clock.
    private func painting(_ name: String, size: CGSize) -> some View {
        Image(name).resizable().scaledToFill()
            .frame(width: size.width, height: max(0, size.height - lift), alignment: .bottom)
            .clipped()
            // Its own foot melts away, so no edge shows beside the card's rounded corners.
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.95),
                                         .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .frame(width: size.width, height: size.height, alignment: .top)
    }
}

/// A prayer's own picture, small (the prayer minis): Home's house at the moment the prayer's time
/// begins, the same picture Home shows then and the pause card shows.
struct PrayerSky: View {
    let slot: PrayerSlot
    let side: CGFloat

    var body: some View {
        SkyPainting(moment: .still(SkyFrame(rawValue: slot.rawValue) ?? .dhuhr), size: CGSize(width: side, height: side))
            // One flat picture, so fading it (a prayer not prayed, a prayer not chosen) can't show
            // the sun's and moon's screen-blended sprites as dark boxes.
            .compositingGroup()
    }
}

/// The house painting at one moment: two neighbouring frames blended, the moon after dusk, and the
/// painted sun laid over the sky only, so it sets behind the roofs. The square painting fills
/// `size`, bottom-aligned, and the sun and moon are placed and sized in its own 0–1 coordinates.
/// Home and the pause card both draw this, so at a prayer's time they show the same picture.
struct SkyPainting: View {
    let moment: SkyMoment
    let size: CGSize
    /// The main door open (Home and the pause card once today's reading is done; the prayer minis
    /// stay closed). The open frames differ only in the doorway, so this fades just the door.
    var doorOpen = false
    /// At Isha the house's five vent clusters glow. With `lights`, only that many are lit, right to
    /// left: Home lights them as today's reading goes on (a fifth each), so the house fills with
    /// light as you read, and the door opens when it's done. nil keeps the painting as painted.
    var lights: Int? = nil

    var body: some View {
        let side = max(size.width, size.height)
        let origin = CGPoint(x: (size.width - side) / 2, y: size.height - side)
        let at = { (p: SkyMoment.Point) in CGPoint(x: origin.x + p.x * side, y: origin.y + p.y * side) }
        ZStack(alignment: .topLeading) {
            frames(open: false)
            frames(open: true).opacity(doorOpen ? 1 : 0)
            // Unlit vents over the Isha frame, for the clusters not lit yet (scripts/build_vents.py).
            if let lights, lights < 5, ishaWeight > 0 {
                ZStack {
                    ForEach(lights..<5, id: \.self) { i in painting("vents-dark-\(i + 1)") }
                }
                .opacity(ishaWeight)
                .animation(.easeInOut(duration: 0.8), value: lights)
            }
            if moment.moon > 0 {
                Image(Art.moon).resizable()
                    .frame(width: side * 0.11, height: side * 0.11)
                    .position(at(.init(x: 0.83, y: 0.37)))
                    .opacity(moment.moon)
                    .blendMode(.screen)
            }
            if let sun = moment.sun {
                ZStack(alignment: .topLeading) {
                    // The painted disc is a third of the sprite: about 6% of the painting.
                    Image(Art.sun).resizable()
                        .frame(width: side * 0.18, height: side * 0.18)
                        .colorMultiply(sunTint)
                        .position(at(sun))
                }
                .frame(width: size.width, height: size.height)
                .mask(painting(Art.houseSky))
                .blendMode(.screen)
            }
        }
        .frame(width: size.width, height: size.height)
        // Painting coordinates, not reading order: the sun crosses right to left, and an Arabic
        // (right-to-left) layout must not mirror its path.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// How much of the Isha frame shows (it blends with Maghrib before and Fajr after).
    private var ishaWeight: Double {
        (moment.from == .isha ? 1 - moment.mix : 0) + (moment.to == .isha ? moment.mix : 0)
    }

    /// Pale at midday, deep orange on the horizon.
    private var sunTint: Color {
        let w = moment.sunWarmth
        return Color(red: 1, green: 0.93 - 0.33 * w, blue: 0.70 - 0.42 * w)
    }

    /// The two neighbouring prayer frames, blended.
    private func frames(open: Bool) -> some View {
        ZStack {
            painting(Art.house(moment.from, open: open))
            painting(Art.house(moment.to, open: open)).opacity(moment.mix)
        }
        .compositingGroup()
    }

    private func painting(_ name: String) -> some View {
        Image(name).resizable().scaledToFill()
            .frame(width: size.width, height: size.height, alignment: .bottom)
            .clipped()
    }
}

/// A sheet's own painting across its top: the place it belongs to, in the light of the hour, melting
/// into the sheet's sky. A sheet with no picture read as bland peach wash (owner, 20 Dec 2026); the
/// paywall, with Home's house on top, didn't, because the wash below reads as the painting's sky.
/// The house for the app's own sheets; the majlis for the family's. The content starts on its ground.
struct SheetPainting: View {
    enum Place { case house, majlis }
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    let place: Place

    /// The band's height, and how much of its faded ground the title stands on.
    static let height: CGFloat = 230
    static let contentTop: CGFloat = 176

    var body: some View {
        let moment = model.skyMoment(system: scheme)
        GeometryReader { g in
            let w = g.size.width
            Group {
                switch place {
                case .house:
                    // The square painting is bottom-aligned; drawing it taller and keeping the top of
                    // the band shows sky, roofline and doors, not the plain ground.
                    SkyPainting(moment: moment, size: CGSize(width: w, height: Self.height + 70))
                        .frame(width: w, height: Self.height, alignment: .top)
                        .clipped()
                case .majlis:
                    ZStack {
                        majlis(Art.majlis(moment.from), width: w)
                        majlis(Art.majlis(moment.to), width: w).opacity(moment.mix)
                    }
                    .compositingGroup()
                }
            }
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.62),
                                         .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
        }
        .frame(height: Self.height)
        .frame(maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The majlis framed on its window and the gathering on the rug, as the family tab shows it.
    private func majlis(_ name: String, width: CGFloat) -> some View {
        Image(name).resizable().scaledToFill()
            .frame(width: width, height: Self.height + 40, alignment: .bottom)
            .frame(width: width, height: Self.height, alignment: .bottom)
            .clipped()
    }
}

extension View {
    /// The sheet's painting behind its top, and the content starting on the painting's ground. Put
    /// it before the sheet's `SkyBackdrop` background, so the painting lies over the sky.
    func sheetPainting(_ place: SheetPainting.Place) -> some View {
        modifier(SheetPaintingModifier(place: place))
    }
}

private struct SheetPaintingModifier: ViewModifier {
    @Environment(\.plainSurface) private var plain
    let place: SheetPainting.Place

    func body(content: Content) -> some View {
        // Off in the side-by-side variants: "~plain" (solid page) and "~wash" (the sky alone).
        if plain || ScreenshotMode.variant == "wash" {
            content
        } else {
            content.safeAreaPadding(.top, SheetPainting.contentTop)
                .background(alignment: .top) { SheetPainting(place: place) }
        }
    }
}
