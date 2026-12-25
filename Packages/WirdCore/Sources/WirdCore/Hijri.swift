import Foundation

public struct HijriDate: Equatable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int
    public init(year: Int, month: Int, day: Int) { self.year = year; self.month = month; self.day = day }
    public var description: String { "\(day)/\(month)/\(year)" }

    public static let ramadan = 9
    public static let shawwal = 10
    public static let dhulHijjah = 12
}

/// Where we are in the Islamic year, which drives the app's modes.
public enum Season: Equatable, Sendable {
    case regular
    /// Before Ramadan, when it's close enough to prepare (≤ 30 days).
    case preRamadan(daysLeft: Int)
    /// `day` of `length`. `tonight` is the night that is ongoing or coming next
    /// (night N falls before day N), or nil if tonight is Eid night.
    case ramadan(day: Int, length: Int, tonight: Int?)
    /// 1–3 Shawwal.
    case eid(day: Int)
    /// From 4 Shawwal: the six fasts and «واصل بعد رمضان».
    case shawwal(day: Int)

    public var isRamadan: Bool { if case .ramadan = self { return true } else { return false } }

    /// From the 21st night on.
    public var isLastTenNights: Bool {
        if case let .ramadan(_, _, tonight?) = self { return tonight >= 21 } else { return false }
    }

    /// Odd night among the last ten: 21, 23, 25, 27, 29.
    public var isOddLastTenNight: Bool {
        if case let .ramadan(_, _, tonight?) = self { return tonight >= 21 && tonight % 2 == 1 } else { return false }
    }
}

/// Umm al-Qura with a whole-calendar adjustment and local observations of Ramadan’s end.
public struct HijriCalendar: Sendable {
    public var adjustment: Int
    public var timeZone: TimeZone

    /// Observed Ramadan length by Hijri year.
    public let ramadanLength: [Int: Int]

    public init(adjustment: Int = 0, timeZone: TimeZone = .current, ramadanLength: [Int: Int] = [:]) {
        self.ramadanLength = ramadanLength.filter { $0.value == 29 || $0.value == 30 }
        self.adjustment = max(-2, min(2, adjustment))
        self.timeZone = timeZone
    }

    /// A civil day of Ramadan. Its prayer times have rules of their own.
    public func isRamadan(_ day: DayKey) -> Bool { date(for: day).month == HijriDate.ramadan }

    /// 1 to 3 Shawwal, as `Season.eid`.
    public func isEid(_ day: DayKey) -> Bool {
        let d = date(for: day)
        return d.month == HijriDate.shawwal && d.day <= 3
    }

    private var islamic: Calendar {
        var c = Calendar(identifier: .islamicUmmAlQura)
        c.timeZone = timeZone
        return c
    }

    /// Start offset from Umm al-Qura and actual length, through the first month that can
    /// absorb a one-day difference. An early Eid can lengthen a 29-day month, a late Eid
    /// can shorten a 30-day one. The shift can pass through Dhu al-Hijjah into the new year.
    private func observedMonth(year: Int, month: Int) -> (offset: Int, length: Int)? {
        guard !ramadanLength.isEmpty, (1...12).contains(month) else { return nil }
        let origin = month >= HijriDate.ramadan ? year : year - 1
        guard let ramadan = ramadanLength[origin] else { return nil }
        if month == HijriDate.ramadan { return (0, ramadan) }

        var offset = ramadan - computedLength(year: origin, month: HijriDate.ramadan)
        var y = origin, m = HijriDate.shawwal
        while offset != 0 {
            let computed = computedLength(year: y, month: m)
            let length = min(30, max(29, computed - offset))
            if y == year && m == month { return (offset, length) }
            offset += length - computed
            m += 1
            if m > 12 { m = 1; y += 1 }
        }
        return nil
    }

    public func date(for day: DayKey) -> HijriDate {
        let shifted = day.adding(days: adjustment).startDate(in: timeZone).addingTimeInterval(12 * 3600)
        let c = islamic.dateComponents([.year, .month, .day], from: shifted)
        let year = c.year!, month = c.month!, number = c.day!
        guard let observed = observedMonth(year: year, month: month) else {
            return HijriDate(year: year, month: month, day: number)
        }
        let n = number - observed.offset
        if n < 1 {
            let y = month == 1 ? year - 1 : year
            let m = month == 1 ? 12 : month - 1
            return HijriDate(year: y, month: m, day: monthLength(year: y, month: m))
        }
        if n > observed.length {
            return HijriDate(year: month == 12 ? year + 1 : year, month: month == 12 ? 1 : month + 1, day: 1)
        }
        return HijriDate(year: year, month: month, day: n)
    }

    /// The Gregorian day for a Hijri date (inverse of `date(for:)`).
    public func day(for hijri: HijriDate) -> DayKey? {
        guard (1...12).contains(hijri.month), (1...30).contains(hijri.day) else { return nil }
        let observed = observedMonth(year: hijri.year, month: hijri.month)
        if hijri.day == 30, (observed?.length ?? computedLength(year: hijri.year, month: hijri.month)) < 30 {
            return nil
        }
        let first = DateComponents(year: hijri.year, month: hijri.month, day: 1, hour: 12)
        guard let d = islamic.date(from: first) else { return nil }
        return DayKey(d, timeZone: timeZone).adding(days: (observed?.offset ?? 0) + hijri.day - 1 - adjustment)
    }

    public func monthLength(year: Int, month: Int) -> Int {
        observedMonth(year: year, month: month)?.length ?? computedLength(year: year, month: month)
    }

    private func computedLength(year: Int, month: Int) -> Int {
        guard let d = islamic.date(from: DateComponents(year: year, month: month, day: 1, hour: 12)),
              let range = islamic.range(of: .day, in: .month, for: d) else { return 30 }
        return range.count
    }

    /// Ramadan's first and last Gregorian days for a Hijri year.
    public func ramadan(ofHijriYear year: Int) -> (start: DayKey, end: DayKey)? {
        let length = monthLength(year: year, month: HijriDate.ramadan)
        guard let start = day(for: HijriDate(year: year, month: HijriDate.ramadan, day: 1)) else { return nil }
        return (start, start.adding(days: length - 1))
    }

    /// The Hijri year whose Eid al-Fitr is current or next on `day`.
    public func eidYear(on day: DayKey) -> Int {
        let h = date(for: day)
        return h.month > HijriDate.shawwal ? h.year + 1 : h.year
    }

    /// The reading days of Eid al-Fitr (1–3 Shawwal) in `year`, when the app keeps the lock off:
    /// the sighting's three days once Ramadan's length is known (`sighted`), otherwise every day
    /// Eid could be after a Ramadan of 29 or 30 days (four days), so a phone left closed never
    /// locks on Eid morning.
    public func eidDays(year: Int, sighted: Bool) -> ClosedRange<DayKey>? {
        guard let ramadan = ramadan(ofHijriYear: year) else { return nil }
        return sighted ? ramadan.end.adding(days: 1)...ramadan.end.adding(days: 3)
                       : ramadan.start.adding(days: 29)...ramadan.start.adding(days: 32)
    }

    /// When the lock stays off for Eid, whatever the plan: leftover Ramadan pages, or a finish date chosen on
    /// Eid morning, don't shut a family's apps on Eid. From reset to reset.
    ///
    /// The days are the sighting's three once it is chosen, or once the 29th's evening has passed and the app is
    /// open on the day after: then the app's own calendar decides (a choice equal to the computed length isn't
    /// stored, so most years were still "unsighted" and left Ramadan 30 or 4 Shawwal open).
    /// - Parameters:
    ///   - civil: the calendar day; `reading`: the reading day, which may still be the evening's.
    public func eidQuiet(civil: DayKey, reading: DayKey, clock: WirdClock) -> [DateInterval] {
        let year = eidYear(on: civil)
        let start = ramadan(ofHijriYear: year)?.start
        let known = ramadanLength[year] != nil || start.map { reading >= $0.adding(days: 29) } == true
        guard let days = eidDays(year: year, sighted: known) else { return [] }
        return [DateInterval(start: clock.start(of: days.lowerBound), end: clock.start(of: days.upperBound.adding(days: 1)))]
    }

    /// The current Ramadan if we're in it, otherwise the next one.
    public func currentOrNextRamadan(from today: DayKey) -> (start: DayKey, end: DayKey)? {
        let h = date(for: today)
        let year = h.month > HijriDate.ramadan ? h.year + 1 : h.year
        return ramadan(ofHijriYear: year)
    }

    /// - Parameter beforeFajr: true between midnight and Fajr, when the night still belongs
    ///   to the current Hijri day number.
    public func season(on today: DayKey, beforeFajr: Bool = false) -> Season {
        let h = date(for: today)
        switch h.month {
        case HijriDate.ramadan:
            let length = monthLength(year: h.year, month: h.month)
            let night = beforeFajr ? h.day : h.day + 1
            return .ramadan(day: h.day, length: length, tonight: night <= length ? night : nil)
        case HijriDate.shawwal:
            return h.day <= 3 ? .eid(day: h.day) : .shawwal(day: h.day)
        default:
            if let r = currentOrNextRamadan(from: today) {
                let left = r.start.days(since: today)
                if left > 0 && left <= 30 { return .preRamadan(daysLeft: left) }
            }
            return .regular
        }
    }
}

extension HijriCalendar {
    static let ramadanLeadDays = 45

    /// Offers follow the civil season, but the plan starts on a reading day.
    public func ramadanWindow(civil: DayKey, reading: DayKey) -> (start: DayKey, end: DayKey)? {
        guard let window = currentOrNextRamadan(from: civil), window.start.days(since: civil) <= Self.ramadanLeadDays else { return nil }
        return (max(window.start, reading), window.end)
    }

    public func canStartShawwal(civil: DayKey, reading: DayKey) -> Bool {
        date(for: civil).month == HijriDate.shawwal && date(for: reading).month == HijriDate.shawwal
    }

    public func ramadanGoal(count: Int, window: (start: DayKey, end: DayKey)) -> WirdGoal {
        .khatmah(count: count, start: window.start, end: window.end,
                 deadline: .ramadan(year: date(for: window.end).year, extraDays: 0))
    }
}

extension WirdGoal {
    /// The editor protects progress on a repeated choice. Older saves can have a fixed
    /// finish extending into next Ramadan, but still belong to the year they started.
    public func matchesGoalChoice(_ offered: WirdGoal, hijri: HijriCalendar) -> Bool {
        switch (self, offered) {
        case let (.daily(a), .daily(b)): return a == b
        case let (.khatmah(a, start, end, _), .khatmah(b, offeredStart, offeredEnd, _)):
            return a == b && start <= offeredEnd && end >= offeredStart
                && hijri.date(for: start).year == hijri.date(for: offeredStart).year
        default: return false
        }
    }

    public func adjustedRamadan(from old: HijriCalendar, to new: HijriCalendar, pending: Bool) -> WirdGoal {
        guard case let .khatmah(count, start, end, deadline) = self else { return self }
        let link: Deadline
        if let deadline {
            link = deadline
        } else {
            // Older versions offered only Ramadan and whole-week extensions. Recover the
            // original offset even if the calendar changed before this upgrade.
            let year = old.date(for: start).year
            guard let base = HijriCalendar(timeZone: old.timeZone).ramadan(ofHijriYear: year),
                  let offset = (-2...2).first(where: { shift in
                      let extra = end.days(since: base.end) + shift
                      let original = start.adding(days: shift)
                      return extra >= 0 && extra.isMultiple(of: 7) && original >= base.start && original <= base.end
                          && (!pending || original == base.start)
                  }) else { return self }
            link = .ramadan(year: year, extraDays: end.days(since: base.end) + offset)
        }
        guard case let .ramadan(year, extra) = link, let window = new.ramadan(ofHijriYear: year) else { return self }
        return .khatmah(count: count, start: pending ? window.start : start,
                        end: window.end.adding(days: extra), deadline: link)
    }
}
