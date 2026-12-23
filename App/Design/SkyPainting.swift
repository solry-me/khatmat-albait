import SwiftUI
import WirdCore

/// A prayer's own picture, small (the prayer minis): Home's house at the moment the prayer's time
/// begins, the same picture Home shows then and the pause card shows.
struct PrayerSky: View {
    let slot: PrayerSlot
    let side: CGFloat

    var body: some View {
        // Only the layer that shows: nothing here ever fades, and with both doors and both hours each small
        // tile held four paintings, so Home's five held twenty (24 Dec 2026).
        SkyPainting(moment: .still(SkyFrame(rawValue: slot.rawValue) ?? .dhuhr), size: CGSize(width: side, height: side), fixed: true)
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
    /// Drawn once and never animated (a widget): only the layers that show. The app keeps both
    /// doors and both frames so they can fade into each other.
    var fixed = false

    var body: some View {
        let side = max(size.width, size.height)
        let origin = CGPoint(x: (size.width - side) / 2, y: size.height - side)
        let at = { (p: SkyMoment.Point) in CGPoint(x: origin.x + p.x * side, y: origin.y + p.y * side) }
        ZStack(alignment: .topLeading) {
            if !fixed || !doorOpen { frames(open: false) }
            if !fixed || doorOpen { frames(open: true).opacity(doorOpen ? 1 : 0) }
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
        // Touches end at the frame too. A picture that fills by its longer side is only cut to the eye:
        // the part cut off still took every touch over it.
        .contentShape(Rectangle())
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
            if !fixed || moment.mix < 0.98 { painting(Art.house(moment.from, open: open)) }
            if !fixed || moment.mix > 0.02 { painting(Art.house(moment.to, open: open)).opacity(moment.mix) }
        }
        .compositingGroup()
    }

    private func painting(_ name: String) -> some View {
        Image(name).resizable().scaledToFill()
            .frame(width: size.width, height: size.height, alignment: .bottom)
            .clipped()
    }
}

/// More of the sky above the house, for a page pulled down past its top. The painting used to grow instead
/// (owner, 24 Dec 2026: "makes the illustrations look bad, instead make the sky extend past a little bit").
/// It is the painting's own sky turned over at its top edge, so the join can't be seen, and drawn out taller
/// so the towers are never reached. Lay it over the scene; it stands above the top.
struct SkyAbove: View {
    static let height: CGFloat = 300
    let moment: SkyMoment
    /// The painting as `SkyPainting` was given it: square, filling by its longer side, standing on its foot.
    let size: CGSize

    var body: some View {
        ZStack {
            sky(Art.house(moment.from, open: false))
            sky(Art.house(moment.to, open: false)).opacity(moment.mix)
        }
        .environment(\.layoutDirection, .leftToRight)
        .modifier(StandsAbove())
    }

    private func sky(_ name: String) -> some View {
        let side = max(size.width, size.height), cut = side - size.height
        return VStack(spacing: 0) {
            // Turned over at the painting's top edge. The towers begin at 47% of the way down.
            Image(name).resizable()
                .frame(width: side, height: Self.height / 0.45)
                .scaleEffect(y: -1)
            // A short band shows less than the whole painting: what it left out comes first.
            if cut > 0 {
                Image(name).resizable().frame(width: side, height: side)
                    .frame(height: cut, alignment: .top).clipped()
            }
        }
        // Exactly this tall: a frame that may stretch takes its content's height when that is more, and the
        // middle of the picture showed instead of its foot (seen on CI, 24 Dec 2026).
        .frame(width: size.width, height: Self.height, alignment: .bottom)
    }
}

/// Puts what continues a painting above its top edge, over it by a hair so no line shows between them.
struct StandsAbove: ViewModifier {
    var height: CGFloat = SkyAbove.height
    func body(content: Content) -> some View {
        content
            .frame(height: height)
            .clipped()
            .offset(y: 0.5 - height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
