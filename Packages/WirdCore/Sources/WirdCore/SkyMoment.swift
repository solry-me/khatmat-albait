import Foundation

/// The painted frames of the big house on Home, one per prayer. At each prayer's time the house
/// shows that prayer's frame alone, exactly as the prayer's pause card does (`still`). Two more
/// stand between them, where one sky can't fade straight into the next: orange into purple went
/// through brown, and blue into orange through beige (scripts/build_sky_between.py).
public enum SkyFrame: String, CaseIterable, Sendable {
    case fajr, dhuhr, afternoon, asr, glow, maghrib, isha

    /// Frames whose sky is dark enough for light text.
    public var isDark: Bool { self == .fajr || self == .glow || self == .maghrib || self == .isha }

    public var phase: SkyPhase {
        switch self {
        case .fajr: return .dawn
        case .dhuhr, .afternoon: return .day
        case .asr: return .golden
        case .glow, .maghrib: return .sunset
        case .isha: return .night
        }
    }
}

/// Where the sky is at a given moment: a blend between two neighbouring frames, the sun on its
/// one path from right to left, and the moon after dusk. Everything moves with the real clock,
/// so the house changes gradually through the day instead of jumping between five pictures.
public struct SkyMoment: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public var x: Double, y: Double
        public init(x: Double, y: Double) { self.x = x; self.y = y }
    }

    public var from: SkyFrame
    public var to: SkyFrame
    /// 0 shows only `from`, 1 only `to`.
    public var mix: Double
    /// The sun's centre in the painting (0–1 on both axes, from the top left), or nil at night.
    public var sun: Point?
    /// 0 at midday (pale), 1 on the horizon (deep orange).
    public var sunWarmth: Double
    /// 0 by day, 1 at night.
    public var moon: Double

    public init(from: SkyFrame, to: SkyFrame, mix: Double, sun: Point?, sunWarmth: Double, moon: Double) {
        self.from = from; self.to = to; self.mix = mix; self.sun = sun; self.sunWarmth = sunWarmth; self.moon = moon
    }

    /// The sky at the moment a prayer's time begins: that prayer's frame alone, with the sun or moon
    /// where `at` puts them then. The pause card for a prayer draws this, so at each prayer's time
    /// Home and the card show the same picture. (Also the still frame when Home follows the system
    /// appearance instead of the clock.)
    public static func still(_ frame: SkyFrame) -> SkyMoment {
        switch frame {
        case .fajr: return SkyMoment(from: .fajr, to: .fajr, mix: 0, sun: nil, sunWarmth: 1, moon: 0)
        case .dhuhr: return SkyMoment(from: .dhuhr, to: .dhuhr, mix: 0, sun: sunPath[1].point, sunWarmth: sunPath[1].warmth, moon: 0)
        case .asr: return SkyMoment(from: .asr, to: .asr, mix: 0, sun: sunPath[2].point, sunWarmth: sunPath[2].warmth, moon: 0)
        case .maghrib: return SkyMoment(from: .maghrib, to: .maghrib, mix: 0, sun: sunPath[3].point, sunWarmth: sunPath[3].warmth, moon: 0)
        case .isha: return SkyMoment(from: .isha, to: .isha, mix: 0, sun: nil, sunWarmth: 1, moon: 1)
        // No prayer begins at these two; their suns are halfway between their neighbours'.
        case .afternoon: return SkyMoment(from: .afternoon, to: .afternoon, mix: 0, sun: Point(x: 0.43, y: 0.36), sunWarmth: 0.2, moon: 0)
        case .glow: return SkyMoment(from: .glow, to: .glow, mix: 0, sun: Point(x: 0.17, y: 0.52), sunWarmth: 0.8, moon: 0)
        }
    }

    /// Two moments look the same: the same frame alone (or the same blend), sun and moon in the same place.
    public func looksLike(_ other: SkyMoment, tolerance: Double = 0.001) -> Bool {
        func shown(_ m: SkyMoment) -> (SkyFrame, SkyFrame, Double) {
            if m.mix < tolerance { return (m.from, m.from, 0) }
            if m.mix > 1 - tolerance { return (m.to, m.to, 0) }
            return (m.from, m.to, m.mix)
        }
        let a = shown(self), b = shown(other)
        guard a.0 == b.0, a.1 == b.1, abs(a.2 - b.2) < tolerance, abs(moon - other.moon) < tolerance else { return false }
        switch (sun, other.sun) {
        case (nil, nil): return true
        case let (p?, q?): return abs(p.x - q.x) < tolerance && abs(p.y - q.y) < tolerance && abs(sunWarmth - other.sunWarmth) < tolerance
        default: return false
        }
    }

    /// The frame that shows most, and so the page colour and light or dark theme. The coral on the
    /// way to the sunset's glow still carries dark words until it is well in (they cross over at
    /// about two thirds: 4:1 for either ink there).
    public var dominant: SkyFrame { mix < (from == .asr && to == .glow ? 0.64 : 0.5) ? from : to }
    public var phase: SkyPhase { dominant.phase }

    /// The sun's path, keyed to the day's times: it comes up on the right, is high just right of
    /// centre at Dhuhr, low on the left at Asr, and sets behind the far-left roofs at Maghrib.
    /// The low roofs' crenellations sit at about y 0.57: a sun there is half hidden by the houses.
    static let sunPath: [(point: Point, warmth: Double)] = [
        (Point(x: 0.93, y: 0.565), 1.0),  // sunrise
        (Point(x: 0.60, y: 0.31), 0.0),   // Dhuhr
        (Point(x: 0.26, y: 0.43), 0.45),  // Asr
        (Point(x: 0.12, y: 0.565), 1.0),  // Maghrib
    ]
    /// How far the sun sinks behind the roofs in the minutes around sunrise and sunset.
    static let sink = 0.06

    public static func at(_ date: Date, times t: PrayerTimesDay) -> SkyMoment {
        func span(_ a: Date, _ b: Date) -> Double {
            let d = b.timeIntervalSince(a)
            return d <= 0 ? 1 : min(1, max(0, date.timeIntervalSince(a) / d))
        }
        func smooth(_ s: Double) -> Double { s * s * (3 - 2 * s) }
        func between(_ a: SkyFrame, _ middle: SkyFrame, _ b: SkyFrame, _ s: Double) -> (SkyFrame, SkyFrame, Double) {
            s < 0.5 ? (a, middle, s * 2) : (middle, b, s * 2 - 1)
        }
        let minute = 60.0
        // Each prayer's frame is reached exactly at its time. Before Fajr the night holds, then
        // pales quickly in its last half hour (as the afternoon warms towards Asr and Maghrib).
        let lastNight = t.fajr.addingTimeInterval(-30 * minute)
        let dawn = pow(span(lastNight, t.fajr), 2.2)
        let firstLight = t.fajr.addingTimeInterval(25 * minute)
        let fullDay = t.sunrise.addingTimeInterval(40 * minute)

        // Frames: night, dawn (held a while after Fajr), day, the long golden afternoon, sunset, night.
        let (from, to, mix): (SkyFrame, SkyFrame, Double)
        if date < lastNight { (from, to, mix) = (.isha, .isha, 0) }
        else if date < t.fajr { (from, to, mix) = (.isha, .fajr, dawn) }
        else if date < firstLight { (from, to, mix) = (.fajr, .fajr, 0) }
        else if date < fullDay { (from, to, mix) = (.fajr, .dhuhr, smooth(span(firstLight, fullDay))) }
        else if date < t.dhuhr { (from, to, mix) = (.dhuhr, .dhuhr, 0) }
        // The afternoon stays bright for a long while, then warms quickly towards each prayer, by
        // way of the frame between them.
        else if date < t.asr { (from, to, mix) = between(.dhuhr, .afternoon, .asr, pow(span(t.dhuhr, t.asr), 2.2)) }
        else if date < t.maghrib { (from, to, mix) = between(.asr, .glow, .maghrib, pow(span(t.asr, t.maghrib), 4.5)) }
        else if date < t.isha { (from, to, mix) = (.maghrib, .isha, smooth(span(t.maghrib, t.isha))) }
        else { (from, to, mix) = (.isha, .isha, 0) }

        // Sun: between the keyed points, rising fast and setting slowly.
        var sun: Point? = nil
        var warmth = 1.0
        let rise = t.sunrise.addingTimeInterval(-10 * minute), set = t.maghrib.addingTimeInterval(8 * minute)
        if date > rise && date < set {
            if date < t.sunrise {
                // Still coming up from behind the roofs on the right.
                let p = sunPath[0].point
                sun = Point(x: p.x, y: p.y + sink * (1 - span(rise, t.sunrise)))
            } else if date >= t.maghrib {
                // Sinking behind the roofs on the far left.
                let p = sunPath[3].point
                sun = Point(x: p.x, y: p.y + sink * span(t.maghrib, set))
            } else {
                let keys = [t.sunrise, t.dhuhr, t.asr, t.maghrib]
                var i = 0
                while i < keys.count - 2 && date >= keys[i + 1] { i += 1 }
                let s = span(keys[i], keys[i + 1])
                let a = sunPath[i], b = sunPath[i + 1]
                // Morning: the climb flattens towards noon. Afternoon: the fall speeds up towards dusk.
                let ys = i == 0 ? 1 - (1 - s) * (1 - s) : s * s
                sun = Point(x: a.point.x + (b.point.x - a.point.x) * s, y: a.point.y + (b.point.y - a.point.y) * ys)
                warmth = a.warmth + (b.warmth - a.warmth) * (i == 0 ? ys : s)
            }
        }

        // Moon: comes out after sunset, stays through the night, fades as the dawn comes.
        let moon: Double
        if date >= t.isha || date < lastNight { moon = 1 }
        else if date >= t.maghrib { moon = smooth(span(t.maghrib.addingTimeInterval(15 * minute), t.isha)) }
        else if date < t.fajr { moon = 1 - dawn }
        else { moon = 0 }

        return SkyMoment(from: from, to: to, mix: mix, sun: sun, sunWarmth: warmth, moon: moon)
    }
}
