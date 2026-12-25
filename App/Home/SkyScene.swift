import SwiftUI
import WirdCore

// The Today screen follows the real time of day. The big house painting blends through five
// frames, one per prayer, reaching each at its prayer's time (when it looks exactly like that
// prayer's pause card); the sun crosses on one path from right to left. The phase of the frame that shows most sets the page
// colour and the light or night theme.

extension AppModel {
    /// The phase the Today screen shows: the real sky, or day/night from the phone's appearance
    /// when the person turned that off.
    var skyPhase: SkyPhase {
        timedSkyPhase ?? (phoneIsDark ? .night : .day)
    }

    /// Where the house painting is: the real sky, or a still day or night frame when the person
    /// turned that off.
    var skyMoment: SkyMoment {
        if settings.skyFollowsTime, let times = prayerTimes { return SkyMoment.at(now, times: times) }
        return .still(phoneIsDark ? .isha : .dhuhr)
    }

    /// The next tick takes the app from day to night, or back.
    var isAboutToTurn: Bool {
        // By the prayers of the day it is now: judged by yesterday's, the morning after was still last night.
        guard !ScreenshotMode.still, let shown = timedSkyPhase,
              let times = prayerTimes(on: DayKey(.now, timeZone: timeZone)) else { return false }
        return SkyPhase.at(.now, times: times).isDark != shown.isDark
    }

    /// The phase from the real sky, or nil when Today follows the system appearance instead.
    var timedSkyPhase: SkyPhase? {
        guard settings.skyFollowsTime, let times = prayerTimes else { return nil }
        return SkyPhase.at(now, times: times)
    }
}

/// The big house on Home in the light of the real hour (see SkyMoment), drawn by SkyPainting. The
/// ground melts into the page, and the day card stands on it. Pulled down, the page shows more sky above it.
struct HouseScene: View {
    let moment: SkyMoment
    /// Today's reading is done: the main door stands open (the promise onboarding makes).
    var doorOpen = false
    /// At night, how many windows are lit (a third of today's reading each); nil: as painted.
    var lights: Int? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Height below the status bar: the square painting minus a little of its sky.
    static func height(width: CGFloat) -> CGFloat { width * 0.93 }
    /// Where its foot starts to melt into the ground below, of its height.
    static let foot: CGFloat = 0.84
    /// How far the day card stands on the painting's ground.
    static let overlap: CGFloat = 44
    /// What the house gives up on days whose card has a season line (DayCard.hasSeasonLine). The
    /// square painting is bottom-aligned, so this scales it a few percent; nothing is cut off.
    static let seasonLineRoom: CGFloat = 28

    var body: some View {
        GeometryReader { g in
            let lag = Depth.lag(reduceMotion)
            ZStack(alignment: .top) {
                GroundFall(painting: .house, moment: moment, from: g.size.height * Self.foot, lag: lag)
                SkyPainting(moment: moment, size: g.size, doorOpen: doorOpen, lights: lights)
                    .meltsAway(from: Self.foot)
                    .overlay(alignment: .top) { SkyAbove(moment: moment) }
                    .animation(.easeInOut(duration: 1.5), value: moment)
                    .animation(.easeInOut(duration: 1.2), value: doorOpen)
                    .farAway(lag: lag)
                GivesWay(painting: .house, moment: moment, from: g.size.height * Self.foot, lag: lag)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The family tab's painting: inside the same house, its majlis, where the family's cushions wait
/// around the mushaf on its stand (their Qur'an circle). Painted in Home's language, so it is the
/// same world; it keeps Home's hour through the same five frames, the window showing the sky. The
/// floor melts into the page, and pulling the page down shows the ceiling going on over our heads.
struct MajlisScene: View {
    let moment: SkyMoment
    let topInset: CGFloat
    static let ceilingLight = Color(hex: 0xFFFCF5).opacity(0.42)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The painting ends this far above the scene's own foot, on which the cards stand: the rug ends just over them, and
    /// the window stays clear of the family's name.
    private static let lift: CGFloat = 28
    /// How much of the picture's foot melts into the floor's colour under it.
    private static let melt = 0.07
    /// Where that starts, in a scene this tall.
    static func foot(height: CGFloat) -> CGFloat { max(0, height - lift) * (1 - melt) }
    /// How tall the scene stands on a screen this wide. Never so low that the window comes up behind the title, which ends
    /// at `title` (at the largest text the family's name lay across its shutters); down to there it gives way to what is
    /// under it, which has only `room` left (an SE hid the last line of the empty house behind its tab bar).
    static func height(width: CGFloat, title: CGFloat, room: CGFloat = .infinity) -> CGFloat {
        max(title + width * 0.573 + lift, min(width * 0.94, room))
    }

    var body: some View {
        GeometryReader { g in
            let lag = Depth.lag(reduceMotion)
            // The painting's foot, on the floor above the cards.
            let foot = max(0, g.size.height - Self.lift)
            ZStack(alignment: .top) {
                // The floor goes on from where the painting's own foot starts to melt.
                GroundFall(painting: .majlis, moment: moment, from: Self.foot(height: g.size.height), lag: lag)
                ZStack {
                    room(moment.from, width: g.size.width, foot: foot)
                    room(moment.to, width: g.size.width, foot: foot).opacity(moment.mix)
                }
                .compositingGroup()
                // The beams go up into the dark of the roof, out of sight before the picture of them ends.
                .overlay(alignment: .top) {
                    SkyAbove(painting: .majlis, moment: moment, melt: 200)
                        .offset(y: foot - g.size.width * (910 + 713) / 1024)
                }
                .animation(.easeInOut(duration: 1.5), value: moment)
                .frame(width: g.size.width, height: g.size.height, alignment: .top)
                .farAway(lag: lag)
                GivesWay(painting: .majlis, moment: moment, from: Self.foot(height: g.size.height), lag: lag)
                if !moment.dominant.isDark {
                    // By day a soft light falls from the top behind the title, whose dark ink crosses a dark
                    // ceiling beam (2.2:1 without it). Gone before the window.
                    LinearGradient(colors: [Self.ceilingLight, Self.ceilingLight.opacity(0)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: topInset + 96)
                        // On up with the ceiling, so no edge shows when the page is pulled down.
                        .overlay(alignment: .top) {
                            Self.ceilingLight.frame(height: SkyAbove.height).offset(y: -SkyAbove.height)
                        }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The painting, as wide as the screen and standing on `foot`, with the ceiling carried on above it
    /// (scripts/build_ceiling.py). A little of its top is behind the screen's edge; nothing is cut or stretched.
    private func room(_ frame: SkyFrame, width: CGFloat, foot: CGFloat) -> some View {
        let tall = width * 910 / 1024, above = width * 713 / 1024
        return VStack(spacing: 0) {
            Image(Art.majlisAbove(frame)).resizable().frame(width: width, height: above)
            Image(Art.majlis(frame)).resizable().frame(width: width, height: tall)
                // Its own foot melts away into the floor's colour under it (GroundFall).
                .meltsAway(from: 1 - Self.melt * foot / max(1, tall))
        }
        .fixedSize()
        .offset(y: foot - tall - above)
    }
}
