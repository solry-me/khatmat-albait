import Adhan
import Foundation

/// Calculation methods offered in Settings, in this order: the Gulf, the Levant, Egypt and the Maghreb, then the rest of
/// the world. adhan-swift's own, and one for each country whose official tables they don't meet (OfficialTimesTests).
public enum PrayerMethod: String, Codable, CaseIterable, Sendable {
    case ummAlQura, dubai, kuwait, qatar, bahrain, oman
    case jordan, palestine, lebanon
    case egyptian, libya, tunisia, algeria, morocco
    case muslimWorldLeague, turkey, tehran, karachi, indonesia, malaysia, singapore
    case europe, france, moonsightingCommittee, northAmerica, australia, newZealand

    /// A sensible default for each country (ISO 3166 code).
    public static func forCountry(_ code: String?) -> PrayerMethod {
        switch code?.uppercased() {
        case "SA", "YE": return .ummAlQura
        case "AE": return .dubai
        case "OM": return .oman
        case "KW": return .kuwait
        case "QA": return .qatar
        case "BH": return .bahrain
        case "EG", "SD", "SY", "IQ": return .egyptian
        case "PS": return .palestine
        case "LB": return .lebanon
        case "LY": return .libya
        case "TN": return .tunisia
        case "JO": return .jordan
        case "MA": return .morocco
        case "DZ": return .algeria
        case "PK", "IN", "BD", "AF": return .karachi
        case "US", "CA": return .northAmerica
        case "TR": return .turkey
        case "SG", "BN": return .singapore
        case "ID": return .indonesia
        case "MY": return .malaysia
        case "IR": return .tehran
        case "GB": return .moonsightingCommittee
        case "DE", "NL", "BE", "SE", "NO": return .europe
        case "FR": return .france
        case "AU": return .australia
        case "NZ": return .newZealand
        default: return .muslimWorldLeague
        }
    }

    var adhan: CalculationMethod {
        switch self {
        case .ummAlQura: return .ummAlQura
        case .dubai: return .dubai
        case .kuwait: return .kuwait
        case .qatar: return .qatar
        case .egyptian: return .egyptian
        case .muslimWorldLeague: return .muslimWorldLeague
        case .karachi: return .karachi
        case .northAmerica: return .northAmerica
        case .turkey: return .turkey
        case .singapore: return .singapore
        case .tehran: return .tehran
        case .moonsightingCommittee: return .moonsightingCommittee
        case .oman, .jordan, .malaysia, .palestine, .libya, .newZealand: return .karachi        // 18° and 18°
        case .bahrain: return .qatar                // 18° and 90 minutes
        case .morocco, .algeria, .tunisia, .france, .australia: return .muslimWorldLeague   // Isha 17°
        case .lebanon: return .egyptian             // Isha 17.5°
        case .indonesia: return .singapore          // 20° and 18°
        case .europe: return .turkey                // Diyanet
        }
    }

    /// The library's method with the minutes the official tables add (OfficialTimesTests has the tables).
    var params: CalculationParameters {
        var p = adhan.params
        switch self {
        case .qatar: p.adjustments = PrayerAdjustments(dhuhr: 1, asr: 1, maghrib: 3, isha: 3)
        case .egyptian: p.adjustments = PrayerAdjustments(dhuhr: -1)
        case .turkey: p.adjustments = PrayerAdjustments(asr: -1)
        case .oman: p.adjustments = PrayerAdjustments(dhuhr: 4, asr: 5, maghrib: 5)
        case .jordan: p.adjustments = PrayerAdjustments(sunrise: -7, maghrib: 7)
        case .algeria: p.adjustments = PrayerAdjustments(maghrib: 3)
        case .malaysia: p.adjustments = PrayerAdjustments(fajr: 2, sunrise: -1, dhuhr: 1, asr: 2, maghrib: 2, isha: 2)
        case .morocco:
            p.fajrAngle = 19
            p.adjustments = PrayerAdjustments(sunrise: -3, dhuhr: 4, maghrib: 5)
        case .dubai: p.adjustments = PrayerAdjustments(asr: -2)
        case .palestine:
            p.ishaAngle = 17.8
            p.adjustments = PrayerAdjustments(fajr: -1, sunrise: -3, dhuhr: -1, asr: -1, maghrib: 6)
        case .lebanon:
            p.fajrAngle = 19
            p.adjustments = PrayerAdjustments(sunrise: -1, dhuhr: -1, asr: -1, maghrib: 4)
        case .libya:
            p.fajrAngle = 18.5
            p.adjustments = PrayerAdjustments(dhuhr: 3, asr: -1, maghrib: 3, isha: 1)
        case .tunisia: p.adjustments = PrayerAdjustments(dhuhr: 6, maghrib: 3)
        case .indonesia: p.adjustments = PrayerAdjustments(fajr: 2, sunrise: -4, dhuhr: 2, asr: 2, maghrib: 3, isha: 2)
        case .europe:
            p.ishaAngle = 16
            p.adjustments = PrayerAdjustments(asr: -2, maghrib: -1, isha: -1)
        case .france: p.adjustments = PrayerAdjustments(dhuhr: 4, maghrib: 4)
        case .australia: p.adjustments = PrayerAdjustments(sunrise: -1, asr: 1, maghrib: 3, isha: 2)
        case .newZealand: p.adjustments = PrayerAdjustments(maghrib: 6)
        default: break
        }
        return p
    }
}

public struct PrayerTimesDay: Equatable, Sendable {
    public let fajr, sunrise, dhuhr, asr, maghrib, isha: Date

    public func time(_ slot: PrayerSlot) -> Date? {
        switch slot {
        case .fajr: return fajr
        case .dhuhr: return dhuhr
        case .asr: return asr
        case .maghrib: return maghrib
        case .isha: return isha
        case .taraweeh, .qiyam: return nil
        }
    }

    /// The next obligatory prayer, including any prayers spilling into the following civil day.
    public func next(after date: Date, includingPreviousNight previous: PrayerTimesDay? = nil) -> (slot: PrayerSlot, time: Date)? {
        var next: (slot: PrayerSlot, time: Date)?
        for times in [self, previous].compactMap({ $0 }) {
            for slot in PrayerSlot.obligatory {
                guard let time = times.time(slot), time > date else { continue }
                if time < (next?.time ?? .distantFuture) { next = (slot, time) }
            }
        }
        return next
    }

    /// The day whose evening owns this night. It changes at Fajr, independently of the wird reset.
    public func nightDay(at date: Date, timeZone: TimeZone) -> DayKey {
        let day = DayKey(date, timeZone: timeZone)
        return date < fajr ? day.previous : day
    }

    /// When a prayer's time ends: sunrise for Fajr, the following prayer for the others, and the
    /// next day's Fajr for Isha (nil when that Fajr isn't known).
    public func end(of slot: PrayerSlot, nextFajr: Date?) -> Date? {
        switch slot {
        case .fajr: return sunrise
        case .dhuhr: return asr
        case .asr: return maghrib
        case .maghrib: return isha
        case .isha: return nextFajr
        case .taraweeh, .qiyam: return nil
        }
    }

    /// A reminder `delay` after the adhan, but never later than halfway through the prayer's
    /// time. Where the time is short (Fajr to sunrise is 16 minutes in a northern summer) a fixed
    /// delay would announce a prayer that has already ended; halfway still leaves time to pray.
    public func reminder(for slot: PrayerSlot, delay: TimeInterval, nextFajr: Date?) -> Date? {
        guard let adhan = time(slot) else { return nil }
        var fire = adhan.addingTimeInterval(delay)
        if let end = end(of: slot, nextFajr: nextFajr) {
            // A fixed Isha interval can put it at or beyond Fajr in a short summer night.
            guard end > adhan else { return nil }
            fire = min(fire, adhan.addingTimeInterval(end.timeIntervalSince(adhan) / 2))
        }
        return fire
    }

    /// The prayer whose time we're currently in (Fajr until sunrise, then nothing until Dhuhr…).
    public func current(at date: Date) -> PrayerSlot? {
        if date >= isha { return .isha }
        if date >= maghrib { return .maghrib }
        if date >= asr { return .asr }
        if date >= dhuhr { return .dhuhr }
        if date >= fajr && date < sunrise { return .fajr }
        return nil
    }

    /// Between Maghrib and Fajr, by the civil day's own times. Without any (far north in winter), a plain evening
    /// window, 18:00 to 05:00.
    public static func isNight(at date: Date, times: PrayerTimesDay?, timeZone: TimeZone) -> Bool {
        guard let times else {
            var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
            let hour = cal.component(.hour, from: date)
            return hour >= 18 || hour < 5
        }
        let current = times.current(at: date)
        return current == .maghrib || current == .isha || date < times.fajr
    }
}

extension WirdClock {
    /// The clock in force at `now`: the reading day turns at that calendar day's Fajr, or at midnight. `hijri`: in London
    /// Fajr itself is five minutes earlier in Ramadan, and the day must turn at the one that is shown.
    public init(at now: Date, location: PrayerLocation, method: PrayerMethod, hijri: HijriCalendar, resetsAtFajr: Bool) {
        let zone = location.timeZone
        guard resetsAtFajr else { self.init(timeZone: zone, resetMinute: 0); return }
        let day = DayKey(now, timeZone: zone)
        guard let fajr = PrayerCalculator.times(on: day, at: location, method: method, inRamadan: hijri.isRamadan(day))?.fajr else {
            self.init(timeZone: zone, resetMinute: Self.resetMinuteWithoutFajr)
            return
        }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute], from: fajr)
        self.init(timeZone: zone, resetMinute: c.hour! * 60 + c.minute!)
    }
}

public struct PrayerLocation: Codable, Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public var timeZoneID: String
    public var countryCode: String?
    public var cityName: String?
    /// Missing on older saves. Only offer to refresh a known device fix, never a pinned city.
    public var deviceDerived: Bool?
    /// The phone's own zone when it was located. Missing on older saves.
    public var deviceZoneID: String?

    public var automaticMethod: PrayerMethod { PrayerMethod.forCountry(countryCode) }

    /// The phone's zone has changed since it was located. The place's own zone isn't enough to tell: a phone can be
    /// kept on another one (set by hand to home's, or under another of the zone's names).
    public func needsRefresh(in zone: TimeZone) -> Bool {
        deviceDerived == true && ![timeZone.identifier, deviceZoneID].contains(zone.identifier)
    }

    /// The place's name once the phone has left it, for the prayers' reminders: until the city is changed their times are
    /// still this one's.
    public func nameWhenAway(in zone: TimeZone) -> String? { needsRefresh(in: zone) ? cityName : nil }

    /// Use the same 0.01° grid for the geocoder and for saved prayer settings.
    public static func roundedCoordinate(_ degrees: Double) -> Double {
        (degrees * 100).rounded() / 100
    }

    public var roundedForStorage: PrayerLocation {
        var result = self
        result.latitude = Self.roundedCoordinate(latitude)
        result.longitude = Self.roundedCoordinate(longitude)
        return result
    }

    /// The coordinate, zone and country must come from the same fix.
    public static func deviceFix(latitude: Double, longitude: Double, zone: TimeZone?, countryCode: String?,
                                 cityName: String?, deviceZone: TimeZone = .current) -> PrayerLocation? {
        guard let zone, let countryCode, !countryCode.isEmpty else { return nil }
        var location = PrayerLocation(latitude: latitude, longitude: longitude, timeZoneID: zone.identifier,
                                      countryCode: countryCode, cityName: cityName)
        location.deviceDerived = true
        location.deviceZoneID = deviceZone.identifier
        return location.roundedForStorage
    }

    public init(latitude: Double, longitude: Double, timeZoneID: String, countryCode: String?, cityName: String?) {
        self.latitude = latitude; self.longitude = longitude
        self.timeZoneID = timeZoneID; self.countryCode = countryCode; self.cityName = cityName
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    /// Makkah, used until the user shares a location.
    public static let makkah = PrayerLocation(latitude: 21.4225, longitude: 39.8262, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: "مكة المكرمة")
}

public enum PrayerCalculator {
    /// - Parameter inRamadan: Umm al-Qura uses Isha 120 min after Maghrib in Ramadan instead of 90.
    public static func times(on day: DayKey, at location: PrayerLocation, method: PrayerMethod, hanafiAsr: Bool = false, inRamadan: Bool = false) -> PrayerTimesDay? {
        let coordinates = Coordinates(latitude: location.latitude, longitude: location.longitude)
        var params = method.params
        params.madhab = hanafiAsr ? .hanafi : .shafi
        if method == .ummAlQura && inRamadan { params.ishaInterval = 120 }
        // The angle itself wherever the sun reaches it, as Diyanet and Dublin's Islamic centre do. A seventh of the
        // night put Fajr up to 28 minutes after it in Ramadan.
        if abs(location.latitude) > 48 { params.highLatitudeRule = .twilightAngle }
        // The London table (East London and London Central Mosques), in Ramadan's months
        if method == .moonsightingCommittee && inRamadan && location.countryCode == "GB" && location.latitude < 55 {
            params.adjustments = PrayerAdjustments(fajr: -5, sunrise: -3, isha: 6)
        }
        func solar(_ d: DayKey) -> PrayerTimesDay? {
            let comps = DateComponents(year: d.year, month: d.month, day: d.day)
            guard let t = PrayerTimes(coordinates: coordinates, date: comps, calculationParameters: params) else { return nil }
            return PrayerTimesDay(fajr: t.fajr, sunrise: t.sunrise, dhuhr: t.dhuhr, asr: t.asr, maghrib: t.maghrib, isha: t.isha)
        }
        guard let times = solar(day) else { return nil }
        // Adhan works on the UTC date. West of 180° with a clock east of UTC (Chatham, Samoa,
        // Kiritimati) that is a different day from the local one: asking for 8 February returns
        // the prayers of the 9th. Use the neighbouring solar date whose Dhuhr falls on the
        // requested local day; the caller's Ramadan flag still follows the requested day.
        let tz = location.timeZone
        let dhuhrDay = DayKey(times.dhuhr, timeZone: tz)
        guard dhuhrDay != day else { return times }
        if let shifted = solar(day.adding(days: dhuhrDay > day ? -1 : 1)), DayKey(shifted.dhuhr, timeZone: tz) == day {
            return shifted
        }
        return times
    }
}
