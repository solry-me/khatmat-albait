import Foundation

/// What a longer record can tell its reader: the year month by month, the pace they really keep and
/// where it leads, the weekdays that hold, and the run that just ended. All from the days already
/// saved on the phone; nothing here is a judgement or a score.
public enum Insights {
    /// How one day of the year stands.
    public enum Light: Equatable, Sendable {
        case lit, missed, paused, ahead
        /// Before the first day of the record, or with no pages asked.
        case none
    }

    public struct Month: Equatable, Sendable {
        public let year: Int
        public let month: Int
        public let days: [Light]
        public init(year: Int, month: Int, days: [Light]) {
            self.year = year; self.month = month; self.days = days
        }
        public var lit: Int { days.filter { $0 == .lit }.count }

        // Each month has a door. Five days in six open it, so a day missed doesn't spoil the month, and a
        // month begun halfway asks only for the days that were left. Paused days count neither way.

        /// The days this month could be lit in: not before the record began, and not paused.
        public var counted: Int { days.filter { $0 != .none && $0 != .paused }.count }
        public var needed: Int { Int((Double(counted) * 5 / 6).rounded(.up)) }
        public var isOpen: Bool { counted > 0 && lit >= needed }
        /// Lit days still to go before it opens.
        public var left: Int { max(0, needed - lit) }
        /// Whether the days ahead are enough to open it.
        public var canOpen: Bool { isOpen || (counted > 0 && lit + days.filter { $0 == .ahead }.count >= needed) }
        /// How near the door is, 0 to 1.
        public var progress: Double { needed > 0 ? min(1, Double(lit) / Double(needed)) : 0 }
        /// Reading reached this month at all.
        public var begun: Bool { days.contains { $0 != .none && $0 != .ahead } || lit > 0 }
    }

    /// Twelve Hijri months: from the month reading began while that is less than a year ago (so the year
    /// to come is seen waiting), then the twelve that end with this one.
    public static func year(of state: WirdState, today: DayKey, hijri: HijriCalendar) -> [Month] {
        let now = hijri.date(for: today)
        let firstDay = state.days.keys.min()
        let first = firstDay.map { hijri.date(for: $0) } ?? now
        func index(_ year: Int, _ month: Int) -> Int { year * 12 + month - 1 }
        let start = max(index(first.year, first.month), index(now.year, now.month) - 11)
        // The first day of this month, then a month at a time either way.
        var opening = today.adding(days: 1 - now.day)
        var at = index(now.year, now.month)
        while at > start {
            let before = hijri.date(for: opening.previous)
            opening = opening.adding(days: -hijri.monthLength(year: before.year, month: before.month))
            at -= 1
        }
        return (0..<12).map { _ in
            let h = hijri.date(for: opening), length = hijri.monthLength(year: h.year, month: h.month)
            let days = (0..<length).map { light(opening.adding(days: $0), in: state, today: today, first: firstDay) }
            opening = opening.adding(days: length)
            return Month(year: h.year, month: h.month, days: days)
        }
    }

    /// This Hijri month.
    public static func month(of state: WirdState, today: DayKey, hijri: HijriCalendar) -> Month {
        let h = hijri.date(for: today), first = today.adding(days: 1 - h.day)
        let length = hijri.monthLength(year: h.year, month: h.month), began = state.days.keys.min()
        return Month(year: h.year, month: h.month, days: (0..<length).map { light(first.adding(days: $0), in: state, today: today, first: began) })
    }

    public static func light(_ day: DayKey, in state: WirdState, today: DayKey) -> Light {
        light(day, in: state, today: today, first: state.days.keys.min())
    }

    /// `first`: the record's first day, found once for a whole month or year.
    private static func light(_ day: DayKey, in state: WirdState, today: DayKey, first: DayKey?) -> Light {
        if state.days[day]?.isComplete == true { return .lit }
        if state.pausedDays.contains(day) { return .paused }
        if day >= today { return .ahead }
        if let record = state.days[day] { return record.target > 0 ? .missed : .none }
        // A day the app stayed closed has no record: missed all the same once reading had begun, as it is
        // for the run (`WirdState.streak`), unless no goal stood then.
        guard let first, day > first, !state.isGoalFreeGap(day) else { return .none }
        return .missed
    }

    /// Pages a day over the last fortnight (or since the record began, if that is shorter), counting the
    /// days with none. Nil until three different days have reading in them: less is a guess.
    public static func pace(of state: WirdState, today: DayKey) -> Double? {
        guard let first = state.days.filter({ !$0.value.pages.isEmpty }).keys.min() else { return nil }
        let span = min(14, today.days(since: first) + 1)
        let recent = (0..<span).map { state.days[today.adding(days: -$0)]?.pages.count ?? 0 }
        guard recent.filter({ $0 > 0 }).count >= 3 else { return nil }
        // Today still under way doesn't drag the pace down.
        let counted = (state.days[today]?.isComplete ?? false) || recent.count == 1 ? recent : Array(recent.dropFirst())
        let pages = counted.reduce(0, +)
        return pages > 0 ? Double(pages) / Double(counted.count) : nil
    }

    /// The day the open khatmah ends if reading goes on at the pace of late.
    public static func finish(of state: WirdState, today: DayKey) -> DayKey? {
        let left = Quran.pageCount - state.khatmahPages.count
        guard left > 0, let pace = pace(of: state, today: today) else { return nil }
        let days = Int((Double(left) / pace).rounded(.up))
        return days <= 3650 ? today.adding(days: days) : nil
    }

    /// For each weekday from Sunday, how many of its days with a goal were completed, out of how many,
    /// over the last twelve weeks before today. Paused days are left out.
    public static func weekdays(of state: WirdState, today: DayKey) -> [(done: Int, of: Int)] {
        var out = Array(repeating: (done: 0, of: 0), count: 7)
        let first = state.days.keys.min()
        for back in 0..<84 {
            let day = today.adding(days: -back)
            switch light(day, in: state, today: today, first: first) {
            case .lit: out[day.weekday].done += 1; out[day.weekday].of += 1
            case .missed: out[day.weekday].of += 1
            default: break
            }
        }
        return out
    }

    /// Pages read in each of the last `count` weeks, oldest first; the last one ends today.
    public static func weeks(_ count: Int, of state: WirdState, today: DayKey) -> [Int] {
        (0..<count).reversed().map { week in
            (0..<7).reduce(0) { $0 + (state.days[today.adding(days: -(week * 7 + $1))]?.pages.count ?? 0) }
        }
    }

    /// The run that ended in the last few days, when nothing has been completed since: how long it was.
    /// Nil while a run is going, for a single day, or once a week has gone by.
    public static func lostRun(of state: WirdState, today: DayKey) -> Int? {
        guard state.streak(asOf: today) == 0 else { return nil }
        for back in 1...7 {
            let day = today.adding(days: -back)
            guard state.days[day]?.isComplete == true else { continue }
            let run = state.streak(asOf: day)
            return run >= 2 ? run : nil
        }
        return nil
    }
}
