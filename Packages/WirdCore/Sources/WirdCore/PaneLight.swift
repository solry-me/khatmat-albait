import Foundation

/// A card on a painted screen (`FrostedCard`) is light laid over what is behind it, and nothing else: no outline, no shadow,
/// no shine, and never darker than what is round it. As Revolut has it (the owner, 25 Dec 2026, "do something like it"),
/// measured on his phone: on their profile a card is the page's own colour with 24 of 255 added to each channel; on their
/// home it is about 62% white. So by night the ground is what stays quiet for the words, never the card.
public enum PaneLight {
    /// How much of it there is.
    public static let night = 0.12, day = 0.62

    /// Its colour at night, from what it lies over: that ground's own, as bright as light is and half gone to white.
    public static func tone(over ground: Tone) -> Tone {
        let most = max(ground.red, ground.green, ground.blue, 0.01)
        return Tone(red: ground.red / most, green: ground.green / most, blue: ground.blue / most).faded(to: Tone(hex: 0xFFFFFF), 0.45)
    }

    public static func tone(over painting: GroundTone.Painting, at moment: SkyMoment) -> Tone {
        let ground = GroundTone.ground(painting, at: moment)
        return tone(over: ground[ground.count / 2])
    }

    /// How far the ground falls into shade where the cards begin, so that the small grey text reads on them (4.5:1): not at
    /// all on Home at Maghrib and Isha, a third or so in the majlis, half where its floor is brightest.
    public static func shade(_ painting: GroundTone.Painting, at moment: SkyMoment) -> Double {
        guard moment.dominant.isDark else { return 0 }
        let behind = spots(painting, at: moment), light = tone(over: painting, at: moment)
        var shade = 0.0
        while shade < 0.7, behind.contains(where: { reads(on: card(over: $0, shade: shade, light: light)) < 4.6 }) { shade += 0.02 }
        return shade
    }

    /// What can be behind small text: all the way down the fall, on each of the ground's colours, with either pool over it.
    static func spots(_ painting: GroundTone.Painting, at moment: SkyMoment) -> [Tone] {
        let pools = GroundLight.pools(painting, at: moment), ground = GroundTone.ground(painting, at: moment)
        return stride(from: 0.055, through: 1, by: 0.05).flatMap { t in
            ground.flatMap { tone in
                let fallen = tone.faded(to: page, GroundTone.share(at: t, dark: true))
                let pool = GroundLight.strength(painting, dark: true) * GroundLight.reach(at: t)
                return [fallen, fallen.faded(to: pools.left, pool), fallen.faded(to: pools.right, pool)]
            }
        }
    }

    static func card(over behind: Tone, shade: Double, light: Tone) -> Tone { behind.faded(to: page, shade).faded(to: light, night) }

    /// The contrast there of the small grey text (`Palette.ink2` at night).
    static func reads(on card: Tone) -> Double { (Tone(hex: 0xD6CFC5).luminance + 0.05) / (card.luminance + 0.05) }

    /// The night's page (`Palette.night`).
    private static let page = Tone(hex: 0x0B0A0A)
}

extension Tone {
    /// As WCAG has it, 0 to 1.
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
