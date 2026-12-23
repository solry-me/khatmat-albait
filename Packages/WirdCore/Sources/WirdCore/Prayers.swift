import Adhan
import Foundation

/// Calculation methods offered in Settings. Mirrors adhan-swift so the app never imports it directly.
public enum PrayerMethod: String, Codable, CaseIterable, Sendable {
    case ummAlQura, dubai, kuwait, qatar, egyptian, muslimWorldLeague, karachi, northAmerica, turkey, singapore, tehran, moonsightingCommittee

    /// A sensible default for each country (ISO 3166 code).
    public static func forCountry(_ code: String?) -> PrayerMethod {
        switch code?.uppercased() {
        case "SA", "YE": return .ummAlQura
        case "AE", "OM": return .dubai
        case "KW": return .kuwait
        case "QA", "BH": return .qatar
        case "EG", "SD", "LY", "SY", "LB", "IQ", "JO", "PS": return .egyptian
        case "PK", "IN", "BD", "AF": return .karachi
        case "US", "CA": return .northAmerica
        case "TR": return .turkey
        case "SG", "MY", "ID", "BN": return .singapore
        case "IR": return .tehran
        case "GB", "IE": return .moonsightingCommittee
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
        }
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

    /// Between Maghrib and Fajr, by the civil day's own times. Without any (far north in winter), a plain
    /// evening window, 18:00 to 05:00 (r37 #11).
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
    /// The clock in force at `now`: the reading day turns at that calendar day's Fajr, or at midnight.
    public init(at now: Date, location: PrayerLocation, method: PrayerMethod, resetsAtFajr: Bool) {
        let zone = location.timeZone
        guard resetsAtFajr else { self.init(timeZone: zone, resetMinute: 0); return }
        guard let fajr = PrayerCalculator.times(on: DayKey(now, timeZone: zone), at: location, method: method)?.fajr else {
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

    /// The phone's zone has changed since it was located. Compared with the place's own zone alone, a phone kept
    /// on another one (set by hand to home's, or under another of the zone's names) was told to update its city on
    /// Home for ever, however often it did.
    public func needsRefresh(in zone: TimeZone) -> Bool {
        deviceDerived == true && ![timeZone.identifier, deviceZoneID].contains(zone.identifier)
    }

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
        var params = method.adhan.params
        params.madhab = hanafiAsr ? .hanafi : .shafi
        if method == .ummAlQura && inRamadan { params.ishaInterval = 120 }
        if abs(location.latitude) > 48 { params.highLatitudeRule = .seventhOfTheNight }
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
