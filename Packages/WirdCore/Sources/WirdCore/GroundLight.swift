import Foundation

/// The light on a painting's ground: two soft pools of the hour's own colours that slide as the phone
/// is tilted, and a warm swell when something is done. Only the maths is here; the app feeds it.
public enum GroundLight {
    /// The colours either side of the ground, left and right on screen, taken from that painting's
    /// sky or lamp: gold and terracotta at Asr, ember and plum at Maghrib, plum and lamplight at Isha. Each is
    /// as bright as the cards over it can carry: a brighter one costs the small text its contrast.
    static func pools(_ painting: GroundTone.Painting, _ frame: SkyFrame) -> (left: Tone, right: Tone) {
        func pair(_ a: UInt32, _ b: UInt32) -> (Tone, Tone) { (Tone(hex: a), Tone(hex: b)) }
        switch (painting, frame) {
        case (.house, .fajr): return pair(0x7A4E86, 0x4E4A92)
        case (.house, .dhuhr): return pair(0xF7DDB0, 0xC3D8F2)
        case (.house, .afternoon): return pair(0xF2C79A, 0xD8B4BC)
        case (.house, .asr): return pair(0xD98F9E, 0xF0AE6A)
        case (.house, .glow): return pair(0xB9566A, 0xD9793E)
        case (.house, .maghrib): return pair(0x8E2F45, 0xB2501F)
        case (.house, .isha): return pair(0x3A1C34, 0x6E3E1C)
        case (.majlis, .fajr): return pair(0x5A4668, 0x8A6468)
        case (.majlis, .dhuhr): return pair(0xF3DCA8, 0xE2BE92)
        case (.majlis, .afternoon): return pair(0xE8B888, 0xEFC890)
        case (.majlis, .asr): return pair(0xC87A50, 0xF0B870)
        case (.majlis, .glow): return pair(0xB4683E, 0xE09A5C)
        case (.majlis, .maghrib): return pair(0x9E5434, 0xD0854A)
        case (.majlis, .isha): return pair(0x5E3014, 0x7A4420)
        case (.lane, _): return frame.isDark ? pair(0x43203A, 0x8A4E1C) : pair(0xD892A4, 0xF3B56C)
        }
    }

    /// The pools at a moment, cross-faded as the painting is.
    public static func pools(_ painting: GroundTone.Painting, at moment: SkyMoment) -> (left: Tone, right: Tone) {
        let a = pools(painting, moment.from), b = pools(painting, moment.to)
        return (a.left.faded(to: b.left, moment.mix), a.right.faded(to: b.right, moment.mix))
    }

    /// How strongly they lie on the ground: quieter once it is dark, when the cards over them are only light (`PaneLight`).
    public static func strength(_ painting: GroundTone.Painting, dark: Bool) -> Double { dark ? 0.4 : painting == .majlis ? 0.6 : 0.76 }

    /// Where down the fall they are, and how much of them: gone before the painting and before the page.
    public static let stops: [(at: Double, share: Double)] = [(0, 0), (0.17, 1), (0.34, 1), (0.62, 0.5), (1, 0)]
    static func reach(at t: Double) -> Double {
        for (a, b) in zip(stops, stops.dropFirst()) where t <= b.at { return a.share + (b.share - a.share) * (t - a.at) / (b.at - a.at) }
        return 0
    }

    /// Where the two stand, across the ground and down it, and how wide they are, all parts of its width or height. In
    /// the majlis the light is the lantern's, so it falls under the lantern; outdoors it comes from the sky's two sides.
    public static func places(_ painting: GroundTone.Painting) -> (left: Place, right: Place) {
        painting == .majlis ? (Place(x: 0.32, y: 0.14, width: 1.25), Place(x: 0.60, y: 0.16, width: 1.3))
            : (Place(x: 0.10, y: 0.30, width: 1.6), Place(x: 0.92, y: 0.40, width: 1.7))
    }
    public struct Place: Sendable { public let x, y, width: Double }

    /// How long a swell lasts.
    public static let swellLength = 1.8

    /// The swell `t` seconds after something was done: up quickly, down slowly, 0 outside it.
    public static func swell(after t: Double) -> Double {
        guard t > 0, t < swellLength else { return 0 }
        let rise = 0.28
        if t < rise { return ease(t / rise) }
        return 1 - ease((t - rise) / (swellLength - rise))
    }

    private static func ease(_ t: Double) -> Double { t * t * (3 - 2 * t) }
}

/// Turns the phone's gravity into a tilt from however it's being held: a quick answer to a movement,
/// then a slow return to rest, so the light is centred for someone reading in bed as for someone
/// standing.
public struct TiltFilter: Equatable, Sendable {
    /// −1…1: right is positive, towards you is positive.
    public private(set) var x = 0.0
    public private(set) var y = 0.0
    private var restX: Double?
    private var restY = 0.0

    /// Gravity (in g) that counts as a full tilt: about twenty degrees.
    static let full = 0.34
    /// Seconds for the light to answer, and for a new way of holding the phone to become its rest.
    static let answer = 0.14, settle = 2.6

    public init() {}

    public mutating func feed(gravityX gx: Double, gravityY gy: Double, dt: Double) {
        guard gx.isFinite, gy.isFinite, dt > 0 else { return }
        guard let rest = restX else { restX = gx; restY = gy; return }
        // After a gap (the app was in the background) start from the way it's held now.
        guard dt < 1 else { restX = gx; restY = gy; x = 0; y = 0; return }
        let slow = 1 - exp(-dt / Self.settle), quick = 1 - exp(-dt / Self.answer)
        let newRest = rest + (gx - rest) * slow
        restX = newRest
        restY += (gy - restY) * slow
        let clamp = { (v: Double) in min(1, max(-1, v / Self.full)) }
        x += (clamp(gx - newRest) - x) * quick
        y += (clamp(gy - restY) - y) * quick
    }

    /// Nothing left to show: the drawing can stop until the phone moves again.
    public var isAtRest: Bool { abs(x) < 0.012 && abs(y) < 0.012 }
}
