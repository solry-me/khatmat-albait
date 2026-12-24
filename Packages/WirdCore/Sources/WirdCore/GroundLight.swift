import Foundation

/// The light on a painting's ground: two soft pools of the hour's own colours that slide as the phone
/// is tilted, and a warm swell when something is done. Only the maths is here; the app feeds it.
public enum GroundLight {
    /// The colours either side of the ground, left and right on screen, taken from that painting's
    /// sky or lamp: gold and terracotta at Asr, ember and plum at Maghrib, moonlight at Isha. Each is
    /// as bright as the cards over it can carry: a brighter one costs the small text its contrast.
    static func pools(_ painting: GroundTone.Painting, _ frame: SkyFrame) -> (left: Tone, right: Tone) {
        func pair(_ a: UInt32, _ b: UInt32) -> (Tone, Tone) { (Tone(hex: a), Tone(hex: b)) }
        switch (painting, frame) {
        case (.house, .fajr): return pair(0xE7A2A0, 0x8E7CC4)
        case (.house, .dhuhr): return pair(0xFFE0A8, 0xBFD4F2)
        case (.house, .afternoon): return pair(0xFFD08A, 0xE2C3AC)
        case (.house, .asr): return pair(0xFFC766, 0xE3874E)
        case (.house, .glow): return pair(0xD69637, 0x96324E)
        case (.house, .maghrib): return pair(0xF26A3A, 0x7A3468)
        case (.house, .isha): return pair(0x2C3350, 0x5B6B94)
        case (.majlis, .fajr): return pair(0x7E5A78, 0x9A6A7A)
        case (.majlis, .dhuhr): return pair(0xC79F80, 0xEBD3B4)
        case (.majlis, .afternoon): return pair(0xC98A5C, 0xEBB77E)
        case (.majlis, .asr): return pair(0xCB6C39, 0xFFB667)
        case (.majlis, .glow): return pair(0x8E3F3A, 0xD9803F)
        case (.majlis, .maghrib): return pair(0x5E2A2E, 0xA8502A)
        case (.majlis, .isha): return pair(0x3A1E24, 0x8A4A22)
        case (.lane, _): return frame.isDark ? pair(0x43203A, 0x8A4E1C) : pair(0xD892A4, 0xF3B56C)
        }
    }

    /// The pools at a moment, cross-faded as the painting is.
    public static func pools(_ painting: GroundTone.Painting, at moment: SkyMoment) -> (left: Tone, right: Tone) {
        let a = pools(painting, moment.from), b = pools(painting, moment.to)
        return (a.left.faded(to: b.left, moment.mix), a.right.faded(to: b.right, moment.mix))
    }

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
