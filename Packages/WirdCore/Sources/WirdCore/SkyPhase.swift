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

    /// The phase of the frame the house painting mostly shows (see SkyMoment), so the page colour
    /// and the light or dark theme turn with the painting.
    public static func at(_ date: Date, times t: PrayerTimesDay) -> SkyPhase {
        SkyMoment.at(date, times: t).phase
    }
}
