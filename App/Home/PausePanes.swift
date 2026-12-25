import SwiftUI
import WirdCore

/// The pause's three steps as three cards that together are the prayer's house: calm, wudu, prayer,
/// right to left. The picture is the clock: it starts grey and fills with its colour as the pause
/// goes by, step by step (colour means passed here, as on Home it means prayed), and once the prayer
/// is confirmed the three cards close up into one whole house.
///
/// It was a framed painting that did nothing over three words with dots between them (owner, 23 Dec
/// 2026: "No point of the painting if its sitting there without a purpose", "i hate how the card were
/// removed and replace with seperation dots"). Nothing lies over the painting: each card's name and
/// its minutes are under its piece.
struct PausePanes: View {
    let slot: PrayerSlot?
    /// How much of each step has gone by, 0 to 1, in order.
    let filled: [Double]
    /// How long each step is, in minutes.
    let minutes: [Int]
    /// The step of now; nil before the pause starts.
    var current: Int? = nil
    /// The prayer is confirmed: one house, no cards.
    var whole = false
    /// Today's reading is done, so the house's door is open, as on Home.
    var doorOpen = false
    /// The windows lit so far today, as on Home (at Isha, the same house as Home's).
    var lights: Int? = nil

    @ScaledMetric(relativeTo: .body) private var footHeight: CGFloat = 60
    @Environment(\.colorScheme) private var scheme

    /// The steps' lengths in a pause of `total` minutes: one to settle, four for wudu, the rest to pray.
    static func minutes(of total: Int) -> [Int] { [1, 4, max(1, total - 5)] }

    /// How much of each step `elapsed` seconds have covered.
    static func filled(elapsed: TimeInterval, minutes: [Int]) -> [Double] {
        var left = elapsed
        return minutes.map { m in
            let length = Double(m) * 60
            defer { left -= length }
            return min(1, max(0, left / length))
        }
    }

    /// The part of the painting shown, across, and the two cuts, in the plain wall either side of the door: each card
    /// holds a whole piece (the house's window, its door, the lane), never half a doorway. They come out small, larger
    /// and largest, in the order of their minutes.
    private static let left = 0.03, right = 1.0, bottom = 0.945
    private static let cuts = [0.828, 0.505]

    private var frame: SkyFrame { slot.flatMap { SkyFrame(rawValue: $0.rawValue) } ?? .dhuhr }

    var body: some View {
        GeometryReader { g in
            let words = min(footHeight, 104), foot: CGFloat = whole ? 0 : words
            let picture = max(0, g.size.height - foot)
            // As wide as the cards; once they are one tall picture, as large as it takes for the sky to reach its top.
            let side = max(g.size.width / CGFloat(Self.right - Self.left), picture / CGFloat(Self.bottom))
            // What is then too wide is left out on both sides.
            let over = max(0, CGFloat(Self.right - Self.left) * side - g.size.width) / 2
            let panes = cards(width: g.size.width, side: side)
            let house = SkyPainting(moment: .still(frame), size: CGSize(width: side, height: side),
                                    doorOpen: doorOpen, lights: lights)
                // One flat picture before it is greyed, or the sun's screen-blended sprite shows as a
                // dark box (as `PrayerSky`).
                .compositingGroup()
                .offset(x: -CGFloat(Self.left) * side - over, y: picture - CGFloat(Self.bottom) * side)
            ZStack(alignment: .topLeading) {
                Palette.card
                ZStack(alignment: .topLeading) {
                    // As grey as a prayer still to pray on Home. At night less faded and a little
                    // lifted: at half strength the house sank into the dark card.
                    house.saturation(0.12)
                        .brightness(scheme == .dark ? 0.07 : 0)
                        .opacity(scheme == .dark ? 0.9 : 0.5)
                    house.mask(alignment: .topLeading) { colour(panes, width: g.size.width) }
                }
                .frame(width: g.size.width, height: picture, alignment: .topLeading)
                .clipped()
                ForEach(0..<3, id: \.self) { i in
                    // Always as tall: as the picture grows over the foot, the words go down out of the card with it. In a
                    // foot that shrank they came up over the painting.
                    label(i)
                        .frame(width: panes[i].width, height: words)
                        .offset(x: panes[i].minX, y: picture)
                        .opacity(whole ? 0 : 1)
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            .mask(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(0..<3, id: \.self) { i in
                        // The house's own corners stay round; those between cards square off as they meet.
                        let inner: CGFloat = whole ? 0 : 22
                        let l: CGFloat = i == 2 ? 30 : inner
                        let r: CGFloat = i == 0 ? 30 : inner
                        UnevenRoundedRectangle(topLeadingRadius: l, bottomLeadingRadius: l,
                                               bottomTrailingRadius: r, topTrailingRadius: r, style: .continuous)
                            // Joined, they overlap by a hair, so no seam shows down the wall.
                            .frame(width: panes[i].width + (whole && i > 0 ? 0.5 : 0))
                            .offset(x: panes[i].minX)
                    }
                }
            }
        }
        // Only a picture. It is a piece of the whole house, a hundred points taller than what shows, and that
        // unseen part lay over the header: the back button never felt a press (owner, 24 Dec 2026).
        .allowsHitTesting(false)
        // Painting coordinates: the steps run right to left by hand, and the house is never mirrored.
        .environment(\.layoutDirection, .leftToRight)
        .modifier(CardShadow())
        // As tall as the page allows; on a short phone or beside large text it gives way first, down
        // to the towers' tops with a little sky (`scrollIfTooTall` asks for ideal heights).
        .frame(minHeight: 196 + min(footHeight, 104), idealHeight: 222 + min(footHeight, 104),
               maxHeight: 324 + min(footHeight, 104))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(whole ? "" : zip(Copy.Pause.steps, minutes)
            .map { "\($0)، \(Copy.Pause.minutes($1))" }.joined(separator: "، "))
        // The step of now only differs to the eye; VoiceOver says which it is.
        .accessibilityValue(current.map { Copy.Pause.stepNow(Copy.Pause.steps[$0]) } ?? "")
        .accessibilityHidden(whole)
    }

    private func cards(width: CGFloat, side: CGFloat) -> [CGRect] {
        let gap: CGFloat = whole ? 0 : 8
        let first = CGFloat(Self.cuts[0] - Self.left) * side, second = CGFloat(Self.cuts[1] - Self.left) * side
        let edges: [(from: CGFloat, to: CGFloat)] = [(first + gap / 2, width), (second + gap / 2, first - gap / 2),
                                                     (0, second - gap / 2)]
        return edges.map { CGRect(x: $0.from, y: 0, width: max(0, $0.to - $0.from), height: 0) }
    }

    /// Colour from the right as far as the pause has come, with a soft edge.
    private func colour(_ panes: [CGRect], width: CGFloat) -> some View {
        let soft: CGFloat = 16
        var front = width + soft
        for (pane, f) in zip(panes, filled) where f > 0 { front = pane.maxX - pane.width * CGFloat(f) }
        if whole || (filled.last ?? 0) >= 1 { front = -soft }
        return HStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: soft)
            Color.black.frame(width: width + 2 * soft)
        }
        // No animation between seconds: the edge moves less than a point in each, and twenty minutes
        // of continuous drawing would only warm the phone. Confirming the prayer animates the rest.
        .offset(x: front - soft / 2)
    }

    private func label(_ i: Int) -> some View {
        let reached = filled[i] > 0 || current == i
        return VStack(spacing: 0) {
            Text(Copy.Pause.steps[i]).font(Typo.display(17))
                .foregroundStyle(reached ? Palette.ink : Palette.ink2)
            // «دقيقة» says one as well, and in the narrowest card the two words were cut at the largest text.
            Text(minutes[i] == 1 ? Copy.Pause.oneMinute : Copy.Pause.minutes(minutes[i])).font(Typo.caption)
                .foregroundStyle(Palette.ink2)
                .takesTurns(minutes[i])
        }
        .lineLimit(1).minimumScaleFactor(0.5)
        .padding(.horizontal, 6)
    }
}
