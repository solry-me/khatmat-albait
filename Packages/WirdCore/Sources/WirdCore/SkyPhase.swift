import Foundation

/// The light outside right now, from the day's prayer times. The Today screen follows it:
/// its painting, page colour and light/dark theme change through the day.
public enum SkyPhase: String, CaseIterable, Sendable {
    /// Fajr until a little after sunrise.
    case dawn
    /// Morning and midday, until Asr.
    case day
    /// Asr until just before Maghrib: long golden light.
    case golden
    /// Around Maghrib, until the sky is dark.
    case sunset
    /// After dusk until Fajr.
    case night

    /// Dark phases use the night theme.
    public var isDark: Bool { self == .dawn || self == .sunset || self == .night }

    public static func at(_ date: Date, times t: PrayerTimesDay) -> SkyPhase {
        if date < t.fajr { return .night }
        if date < t.sunrise.addingTimeInterval(20 * 60) { return .dawn }
        if date < t.asr { return .day }
        if date < t.maghrib.addingTimeInterval(-15 * 60) { return .golden }
        if date < t.maghrib.addingTimeInterval(45 * 60) { return .sunset }
        return .night
    }
}
