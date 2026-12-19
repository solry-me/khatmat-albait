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
    /// 4–29/30 Shawwal: the six fasts and «واصل بعد رمضان».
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

/// Umm al-Qura Hijri calendar with a ±1 day adjustment (countries can start a month a day apart).
public struct HijriCalendar: Sendable {
    public var adjustment: Int
    public var timeZone: TimeZone

    public init(adjustment: Int = 0, timeZone: TimeZone = .current) {
        self.adjustment = max(-2, min(2, adjustment))
        self.timeZone = timeZone
    }

    private var islamic: Calendar {
        var c = Calendar(identifier: .islamicUmmAlQura)
        c.timeZone = timeZone
        return c
    }

    public func date(for day: DayKey) -> HijriDate {
        let shifted = day.adding(days: adjustment).startDate(in: timeZone).addingTimeInterval(12 * 3600)
        let c = islamic.dateComponents([.year, .month, .day], from: shifted)
        return HijriDate(year: c.year!, month: c.month!, day: c.day!)
    }

    /// The Gregorian day for a Hijri date (inverse of `date(for:)`).
    public func day(for hijri: HijriDate) -> DayKey? {
        guard let d = islamic.date(from: DateComponents(year: hijri.year, month: hijri.month, day: hijri.day, hour: 12)) else { return nil }
        return DayKey(d, timeZone: timeZone).adding(days: -adjustment)
    }

    public func monthLength(year: Int, month: Int) -> Int {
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
    /// Offers follow the civil season, but the plan starts on a reading day.
    public func ramadanWindow(civil: DayKey, reading: DayKey) -> (start: DayKey, end: DayKey)? {
        guard let window = currentOrNextRamadan(from: civil), window.start.days(since: civil) <= 45 else { return nil }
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
