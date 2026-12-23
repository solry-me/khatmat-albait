import SwiftUI
import WirdCore

/// The ground under a painting, carried on down the screen until it is the page (owner, 23 Dec 2026).
/// It belongs to the picture: it starts where the painting's own foot melts away, in the colour the
/// painting stands on, and scrolls with it. It replaced a wash fixed behind the whole screen, whose
/// colours were its own, so the majlis floor stopped at a line and a paler peach began.
struct GroundFall: View {
    let painting: GroundTone.Painting
    let moment: SkyMoment
    /// How far down the painting its foot starts to fade: solid ground above, the fall below.
    let from: CGFloat
    /// The fall's length: about half a screen, so it ends near the main button.
    var reach: CGFloat = 430
    /// How far the page is scrolled, and pulled down past its top (a scrolling screen only).
    var scrolled: CGFloat = 0
    var pull: CGFloat = 0

    var body: some View {
        let dark = moment.dominant.isDark, ground = GroundTone.ground(painting, at: moment)
        // It leaves with the painting until its solid ground has gone by; then it stays at the top of
        // the screen, a little paler, so a scrolled page keeps the hour's light and never goes flat.
        let past = max(0, scrolled - from)
        // Nothing until the painting has its size: on the very first layout pass it has none, and the
        // ground would show alone where the picture is about to be.
        if from > 60 {
        VStack(spacing: 0) {
            Color(ground).frame(height: max(0, from))
            LinearGradient(from: ground, dark: dark)
                .overlay { GroundPools(painting: painting, moment: moment, scrolled: scrolled, pull: pull) }
                .frame(height: reach + pull * 0.6)
                .breathes()
        }
        .overlay { (dark ? Palette.night : Palette.plainPage).opacity(0.4 * min(1, past / 260)) }
        .offset(y: past)
        .animation(.easeInOut(duration: 1.5), value: moment)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        }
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
        let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled || ScreenshotMode.screen != nil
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
