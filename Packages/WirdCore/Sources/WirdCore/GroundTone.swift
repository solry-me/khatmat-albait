import Foundation

/// A colour as the paintings and the page give it (sRGB, 0–1).
public struct Tone: Equatable, Sendable {
    public var red, green, blue: Double

    public init(red: Double, green: Double, blue: Double) { self.red = red; self.green = green; self.blue = blue }

    public init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// Blended as two pictures cross-fade on screen.
    func faded(to other: Tone, _ t: Double) -> Tone {
        Tone(red: red + (other.red - red) * t, green: green + (other.green - green) * t, blue: blue + (other.blue - blue) * t)
    }

    /// OKLab: equal steps look equal, so a long fall between two colours has no grey or muddy middle.
    var lab: (l: Double, a: Double, b: Double) {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let r = linear(red), g = linear(green), b = linear(blue)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    init(lab: (l: Double, a: Double, b: Double)) {
        let l = pow(lab.l + 0.3963377774 * lab.a + 0.2158037573 * lab.b, 3)
        let m = pow(lab.l - 0.1055613458 * lab.a - 0.0638541728 * lab.b, 3)
        let s = pow(lab.l - 0.0894841775 * lab.a - 1.2914855480 * lab.b, 3)
        func gamma(_ c: Double) -> Double {
            let c = min(1, max(0, c))
            return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055
        }
        self.init(red: gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                  green: gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                  blue: gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s))
    }
}

/// The colour under a painting. A painted screen carries on from the ground its picture stands on
/// and falls to the page (owner, 23 Dec 2026: "they should extend relative to the illustration down
/// to the background color"), so there is never a second colour starting where the painting stops.
public enum GroundTone {
    /// The lane stands on the pages that offer Plus: two pictures, the night's and the dusk's.
    public enum Painting: CaseIterable, Sendable { case house, majlis, lane }

    /// Each painting's own ground at its foot, in seven places from its left edge to its right, sampled by
    /// scripts/sample_ground.py. Run it again after a painting changes. (One colour for the whole width drew a line
    /// under the majlis at night, whose floor is lamplit in the middle and dark at its sides: owner, 25 Dec 2026.)
    static func ground(_ painting: Painting, _ frame: SkyFrame) -> [Tone] {
        func tones(_ hexes: UInt32...) -> [Tone] { hexes.map(Tone.init(hex:)) }
        switch (painting, frame) {
        case (.house, .fajr): return tones(0x5A425B, 0x59425B, 0x59425B, 0x5A425C, 0x59425B, 0x5A425B, 0x58415B)
        case (.house, .dhuhr): return tones(0xF7D3A8, 0xF7D2A8, 0xF7D2A8, 0xF7D2A7, 0xF7D2A8, 0xF7D2A8, 0xF7D2A8)
        case (.house, .afternoon): return tones(0xE8B796, 0xE7B796, 0xE7B796, 0xE7B796, 0xE7B796, 0xE7B796, 0xE7B796)
        case (.house, .asr): return tones(0xD79C84, 0xD79C84, 0xD79C84, 0xD79C83, 0xD79C84, 0xD79C84, 0xD79C83)
        case (.house, .glow): return tones(0x9B6151, 0x9B6152, 0x9B6152, 0x9B6151, 0x9B6152, 0x9B6152, 0x9B6152)
        case (.house, .maghrib): return tones(0x622B24, 0x622B24, 0x622B24, 0x612B24, 0x612B25, 0x612B24, 0x612B25)
        case (.house, .isha): return tones(0x3B2316, 0x3B2417, 0x3B2417, 0x3B2417, 0x3B2417, 0x3B2317, 0x3B2417)
        case (.majlis, .fajr): return tones(0x674C5C, 0x6C4F5A, 0x7B575E, 0x8D5F5C, 0x8A5F60, 0x75545D, 0x694E5C)
        case (.majlis, .dhuhr): return tones(0xE7CB9A, 0xE8CA97, 0xEACE99, 0xE5C490, 0xE7C997, 0xE8CC99, 0xE7CA9B)
        case (.majlis, .afternoon): return tones(0xE0AE7E, 0xE1AE7B, 0xE2B17C, 0xDEA976, 0xE0AD7B, 0xE1B07D, 0xE0AD7E)
        case (.majlis, .asr): return tones(0xD89161, 0xD9915E, 0xDB9460, 0xD68C5A, 0xD8905E, 0xD99360, 0xD79261)
        case (.majlis, .glow): return tones(0xC77F4F, 0xC9804E, 0xCF8450, 0xCB7E4C, 0xCD814F, 0xCB8250, 0xC77F50)
        case (.majlis, .maghrib): return tones(0xB86E3F, 0xBC703F, 0xCA7841, 0xD27A40, 0xD27C43, 0xC47541, 0xBA7040)
        case (.majlis, .isha): return tones(0x25130C, 0x351C0F, 0x643417, 0xAB5823, 0x9E5222, 0x542C15, 0x311A0F)
        case (.lane, _):
            return frame.isDark ? tones(0x643A23, 0x623923, 0x633923, 0x693D24, 0x6E4024, 0x693D22, 0x633A23)
                : tones(0xE1AA86, 0xDFA986, 0xE1A780, 0xE3A67C, 0xE7A878, 0xE3A477, 0xE1A77F)
        }
    }

    /// The ground at a moment: its two frames cross-faded, as the painting is.
    public static func ground(_ painting: Painting, at moment: SkyMoment) -> [Tone] {
        zip(ground(painting, moment.from), ground(painting, moment.to)).map { $0.faded(to: $1, moment.mix) }
    }

    /// Each painting's own colour along its top edge (the open sky, the ceiling), sampled by the same script.
    static func above(_ painting: Painting, _ frame: SkyFrame) -> Tone {
        switch (painting, frame) {
        case (.house, .fajr): return Tone(hex: 0x111346)
        case (.house, .dhuhr): return Tone(hex: 0x82ABE1)
        case (.house, .afternoon): return Tone(hex: 0x8AA8DA)
        case (.house, .asr): return Tone(hex: 0xC692A6)
        case (.house, .glow): return Tone(hex: 0x7E5066)
        case (.house, .maghrib): return Tone(hex: 0x3D152D)
        case (.house, .isha): return Tone(hex: 0x0B090A)
        case (.majlis, .fajr): return Tone(hex: 0x4A2E37)
        case (.majlis, .dhuhr): return Tone(hex: 0xB77E5E)
        case (.majlis, .afternoon): return Tone(hex: 0xAE6D4C)
        case (.majlis, .asr): return Tone(hex: 0xA45A3A)
        case (.majlis, .glow): return Tone(hex: 0x964F30)
        case (.majlis, .maghrib): return Tone(hex: 0x884425)
        case (.majlis, .isha): return Tone(hex: 0x140907)
        case (.lane, _): return Tone(hex: frame.isDark ? 0x090708 : 0xC490A3)
        }
    }

    /// What goes on above a painting, as `ground` does under it.
    public static func above(_ painting: Painting, at moment: SkyMoment) -> Tone {
        above(painting, moment.from).faded(to: above(painting, moment.to), moment.mix)
    }

    /// The fall from `ground` to `page`, as gradient stops from 0 to 1. Towards a dark page it
    /// darkens early, as light leaves the ground away from the house; towards a light one it eases
    /// in and out. Both ends are exact, so neither the painting nor the page shows a seam.
    public static func fall(from ground: Tone, to page: Tone, dark: Bool, steps: Int = 16) -> [(location: Double, tone: Tone)] {
        let a = ground.lab, b = page.lab
        return (0..<steps).map { i in
            let t = Double(i) / Double(steps - 1)
            if i == 0 { return (0, ground) }
            if i == steps - 1 { return (1, page) }
            let e = share(at: t, dark: dark)
            return (t, Tone(lab: (a.l + (b.l - a.l) * e, a.a + (b.a - a.a) * e, a.b + (b.b - a.b) * e)))
        }
    }

    /// How much of the page there is `t` of the way down the fall, 0 to 1.
    public static func share(at t: Double, dark: Bool) -> Double { dark ? 1 - pow(1 - t, 1.7) : t * t * (3 - 2 * t) }
}
