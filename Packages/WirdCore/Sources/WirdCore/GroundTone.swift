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

    /// Each painting's own ground at its foot, sampled by scripts/sample_ground.py. Run it again
    /// after a painting changes.
    static func ground(_ painting: Painting, _ frame: SkyFrame) -> Tone {
        switch (painting, frame) {
        case (.house, .fajr): return Tone(hex: 0x59425B)
        case (.house, .dhuhr): return Tone(hex: 0xF7D2A8)
        case (.house, .afternoon): return Tone(hex: 0xE7B796)
        case (.house, .asr): return Tone(hex: 0xD79C84)
        case (.house, .glow): return Tone(hex: 0x9B6151)
        case (.house, .maghrib): return Tone(hex: 0x622B24)
        case (.house, .isha): return Tone(hex: 0x221512)
        case (.majlis, .fajr): return Tone(hex: 0x6F4F59)
        case (.majlis, .dhuhr): return Tone(hex: 0xE6C794)
        case (.majlis, .afternoon): return Tone(hex: 0xDEAB78)
        case (.majlis, .asr): return Tone(hex: 0xD78E5C)
        case (.majlis, .glow): return Tone(hex: 0xC97E4D)
        case (.majlis, .maghrib): return Tone(hex: 0xBD6F3E)
        case (.majlis, .isha): return Tone(hex: 0x422211)
        case (.lane, _): return Tone(hex: frame.isDark ? 0x623922 : 0xE1A97B)
        }
    }

    /// The ground at a moment: its two frames cross-faded, as the painting is.
    public static func ground(_ painting: Painting, at moment: SkyMoment) -> Tone {
        ground(painting, moment.from).faded(to: ground(painting, moment.to), moment.mix)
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
            let e = dark ? 1 - pow(1 - t, 1.7) : t * t * (3 - 2 * t)
            return (t, Tone(lab: (a.l + (b.l - a.l) * e, a.a + (b.a - a.a) * e, a.b + (b.b - a.b) * e)))
        }
    }
}
