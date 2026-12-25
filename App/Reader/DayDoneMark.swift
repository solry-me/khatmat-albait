import SwiftUI
import WirdCore

/// Today's reading is done, and it is said without anything coming over the page: a light goes once round the camera's
/// island, the day's circle closing, and the island grows for a moment to say so in the strip over the page's first line.
/// (The card came back over the words with a gleam across it, in the middle of someone's reading.) With the card on the
/// screen, that is where it stands written, and only the light goes round.
struct DayDoneMark: View {
    let focus: ReadingFocus
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The light's way round: whether it is on it, how far it has come, and how thick it is.
    @State private var ring = false
    @State private var head: CGFloat = 0
    @State private var thick: CGFloat = DayDoneMark.light
    /// The black of the island: there at all, and grown.
    @State private var out = false
    @State private var open = false
    @State private var closed = 0

    private static let light: CGFloat = 2.4
    private static let island = CGSize(width: 126, height: 37)
    /// Beside the clock and the battery with room to spare.
    private static let wide: CGFloat = 176

    var body: some View {
        GeometryReader { geo in
            // The island stands 48 points over the end of its safe area, on every phone that has one (59 to 68 points).
            // Without one the black comes from the notch, or from over the screen's edge.
            let top = geo.safeAreaInsets.top, hasIsland = top > 54
            let y: CGFloat = hasIsland ? top - 48 : -40
            let shut = hasIsland ? Self.island.height : 36
            let grown = (top > 40 ? top + 11 : 42) - y
            ZStack(alignment: .top) {
                if out {
                    RoundedRectangle(cornerRadius: open ? 24 : shut / 2, style: .continuous).fill(.black)
                        .overlay(alignment: .bottom) { words.padding(.bottom, 6) }
                        .clipShape(RoundedRectangle(cornerRadius: open ? 24 : shut / 2, style: .continuous))
                        .frame(width: open ? Self.wide : Self.island.width, height: open ? grown : shut)
                        .offset(y: y)
                }
                if hasIsland, ring {
                    // Round from the right, as reading goes.
                    Capsule(style: .continuous).trim(from: 0, to: head)
                        .stroke(Palette.saffron, style: StrokeStyle(lineWidth: thick, lineCap: .round))
                        .frame(width: Self.island.width + 6, height: Self.island.height + 6)
                        .offset(y: y - 3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .offset(y: -top)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)      // VoiceOver is told (`ReaderView`)
        .sensoryFeedback(.success, trigger: closed)
        .onChange(of: focus.on) { _, on in if !on, open { withAnimation(.smooth(duration: 0.3)) { open = false } } }
        .task(id: focus.done) {
            // Once for each day done: the tab coming back starts this again.
            guard focus.said < focus.done else { return }
            focus.said = focus.done
            await say()
        }
    }

    private var words: some View {
        HStack(spacing: 5) {
            Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Palette.saffronOnTeal)
            Text(Copy.Home.wirdDone).font(Typo.ui(13, .bold)).foregroundStyle(Palette.onNight)
        }
        .fixedSize()
        // The strip is as tall as it is; whoever needs larger words finds them on the card.
        .dynamicTypeSize(.large)
    }

    /// One thing after the other, each begun when the last has truly ended and not when it should have: on a slow phone,
    /// timed by the clock, the light was still on its way round as the island grew, and crossed the words.
    private func say() async {
        clear()
        ring = !reduceMotion
        // The page that was turned comes to rest first.
        guard await wait(0.55) else { return clear() }
        if !reduceMotion { guard await move(.easeInOut(duration: 0.85), 0.85, { head = 1 }) else { return clear() } }
        closed += 1
        if !reduceMotion {
            // The circle is closed: it is seen so, and is gone before the island moves.
            guard await wait(0.14), await move(.easeIn(duration: 0.16), 0.16, { thick = 0 }) else { return clear() }
            ring = false
        }
        guard focus.on else { return clear() }
        out = true
        // Seen as the island first, or there would be nothing for it to grow from.
        guard await wait(0.05), await move(.spring(response: 0.42, dampingFraction: 0.78), 0.6, { open = true }),
              await wait(2.2) else { return clear() }
        _ = await move(.smooth(duration: 0.34), 0.34, { open = false })
        clear()
    }

    private func wait(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }

    /// A movement, to its end. False if the reader has gone meanwhile.
    private func move(_ animation: Animation, _ seconds: Double, _ change: () -> Void) async -> Bool {
        final class End { var reached = false }
        let end = End()
        withAnimation(reduceMotion ? nil : animation, change) { end.reached = true }
        // An end that iOS never tells of mustn't leave the black over the page.
        for _ in 0..<Int(seconds * 15 / 0.02) where !end.reached && !Task.isCancelled { try? await Task.sleep(for: .milliseconds(20)) }
        return !Task.isCancelled
    }

    private func clear() {
        ring = false
        head = 0
        thick = Self.light
        out = false
        open = false
    }
}
