import Foundation

/// What a longer record can tell its reader: the year month by month, and the run that just ended. All from the days already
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
