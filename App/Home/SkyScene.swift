import SwiftUI
import WirdCore

// The Today screen follows the time of day: dawn, day, golden Asr light, sunset, night.
// Each phase has its own painting of the same wall and door, a page colour the painting melts
// into, and the light or night theme. Small live touches: stars twinkle, the lantern flickers,
// and the door answers a tap.

extension SkyPhase {
    var label: String {
        switch self {
        case .dawn: return "الفجر"
        case .day: return "النهار"
        case .golden: return "العصر"
        case .sunset: return "المغرب"
        case .night: return "الليل"
        }
    }

    var symbol: String {
        switch self {
        case .dawn: return "sun.horizon.fill"
        case .day: return "sun.max.fill"
        case .golden: return "sun.min.fill"
        case .sunset: return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    func hero(open: Bool) -> String { "hero-\(rawValue)-\(open ? "open" : "closed")" }

    /// The page colour the painting's ground melts into (and the Today background).
    var page: Color {
        switch self {
        case .dawn: return Color(hex: 0x1A1C33)
        case .day: return Color(hex: 0xFBF4E6)
        case .golden: return Color(hex: 0xFBEAD0)
        case .sunset: return Color(hex: 0x241A2E)
        case .night: return Color(hex: 0x131524)
        }
    }

    var hasStars: Bool { self == .night || self == .dawn }
    var lanternLit: Bool { isDark }
}

extension AppModel {
    /// The phase the Today screen shows: the real sky, or day/night from the system appearance
    /// when the person turned that off.
    func skyPhase(system: ColorScheme) -> SkyPhase {
        timedSkyPhase ?? (system == .dark ? .night : .day)
    }

    /// The phase from the real sky, or nil when Today follows the system appearance instead.
    var timedSkyPhase: SkyPhase? {
        guard settings.skyFollowsTime, let times = prayerTimes else { return nil }
        return SkyPhase.at(now, times: times)
    }
}

/// Maps a point in the painting (0–1 in both axes) to the view, for a 2:3 painting drawn with
/// scaledToFill and bottom alignment.
struct PaintingGeometry {
    let size: CGSize
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        let s = max(size.width / 1024, size.height / 1536)
        let w = 1024 * s, h = 1536 * s
        return CGPoint(x: (size.width - w) / 2 + u * w, y: size.height - h + v * h)
    }
    var scale: CGFloat { max(size.width / 1024, size.height / 1536) * 1024 / 390 }
}

/// Twinkling stars in the empty sky band (night and dawn).
struct StarField: View {
    var dawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let stars: [(CGFloat, CGFloat, CGFloat, Double)] = (0..<34).map { i in
        // Deterministic scatter (no randomness between launches).
        let x = CGFloat((i * 73 + 17) % 100) / 100
        let y = CGFloat((i * 41 + 7) % 100) / 100
        let r = CGFloat(0.8 + Double((i * 29) % 10) / 7)
        return (x, y, r, Double(i) * 0.7)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                for (x, y, r, phase) in Self.stars where !(x > 0.3 && y > 0.22 && y < 0.8) || size.height < 120 {
                    // (Keeps the band behind the right-aligned greeting and date clear of stars.)
                    let twinkle = reduceMotion ? 0.8 : 0.35 + 0.65 * abs(sin(t * (0.6 + phase.truncatingRemainder(dividingBy: 1.3)) + phase))
                    let alpha = dawn ? twinkle * (1 - Double(y)) * 0.7 : twinkle
                    let rect = CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(alpha)))
                    if r > 1.8 {
                        ctx.fill(Path(ellipseIn: rect.insetBy(dx: -r * 1.6, dy: -r * 1.6)), with: .color(.white.opacity(alpha * 0.12)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A warm, softly flickering glow over the painted lantern.
struct LanternGlow: View {
    var radius: CGFloat = 70
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let flicker = reduceMotion ? 0.5 : 0.42 + 0.12 * sin(t * 7.3) + 0.07 * sin(t * 13.1 + 1.7) + 0.05 * sin(t * 2.1)
            RadialGradient(colors: [Color(hex: 0xFFD27A, alpha: flicker), Color(hex: 0xFFB224, alpha: flicker * 0.35), .clear],
                           center: .center, startRadius: 2, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .blendMode(.screen)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
