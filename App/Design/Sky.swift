import SwiftUI
import WirdCore

/// The sky behind the home arch follows the real sky, using today's prayer times:
/// night after Isha, dawn after Fajr, day, golden afternoon after Asr, dusk after Maghrib.
enum SkyPhase: String, CaseIterable {
    case night, dawn, day, afternoon, dusk

    static func at(_ date: Date, times: PrayerTimesDay?) -> SkyPhase {
        guard let t = times else { return .afternoon }
        if date < t.fajr || date >= t.isha { return .night }
        if date < t.sunrise.addingTimeInterval(45 * 60) { return .dawn }
        if date < t.asr { return .day }
        if date < t.maghrib { return .afternoon }
        return .dusk
    }

    /// Bottom (horizon) to top colours.
    var colors: [Color] {
        switch self {
        case .night: return ([0x3A2F63, 0x22214A, 0x14152F, 0x0D0E22] as [UInt32]).map { Color(hex: $0) }
        case .dawn: return ([0xF0A36A, 0xB66C86, 0x4B3E78, 0x1E1D42] as [UInt32]).map { Color(hex: $0) }
        case .day: return ([0xF2D3A5, 0x9DB3CF, 0x5C7FAE, 0x34558A] as [UInt32]).map { Color(hex: $0) }
        case .afternoon: return ([0xE89A5B, 0xB9677A, 0x4B3E78, 0x1E1D42] as [UInt32]).map { Color(hex: $0) }
        case .dusk: return ([0xD9794F, 0x8A4A6E, 0x3A2C5E, 0x17173A] as [UInt32]).map { Color(hex: $0) }
        }
    }

    var hasStars: Bool { self == .night || self == .dusk }
}

struct SkyBackground: View {
    var phase: SkyPhase

    var body: some View {
        ZStack {
            RadialGradient(colors: phase.colors, center: UnitPoint(x: 0.5, y: 1.15), startRadius: 10, endRadius: 520)
            if phase.hasStars {
                StarField().opacity(phase == .night ? 0.9 : 0.45)
            }
        }
    }
}

/// A fixed, hand-placed scattering of tiny stars (deterministic so screenshots are stable).
struct StarField: View {
    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (0.08, 0.10, 1.4), (0.18, 0.28, 1.0), (0.27, 0.07, 1.8), (0.36, 0.20, 1.0), (0.44, 0.05, 1.2),
        (0.58, 0.14, 1.0), (0.66, 0.04, 1.6), (0.74, 0.24, 1.1), (0.83, 0.09, 1.3), (0.93, 0.19, 1.0),
        (0.12, 0.42, 1.0), (0.89, 0.40, 1.2), (0.05, 0.62, 0.9), (0.95, 0.58, 1.0), (0.22, 0.52, 0.8),
        (0.78, 0.50, 0.9), (0.50, 0.30, 0.8), (0.31, 0.36, 1.1),
    ]

    var body: some View {
        Canvas { ctx, size in
            for (x, y, r) in Self.stars {
                let rect = CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.85)))
            }
        }
        .allowsHitTesting(false)
    }
}
