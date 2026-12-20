import Foundation

// Ramadan into Eid and Shawwal (r33 journey): what is left of a dated khatmah once its day has
// passed, a finish date that keeps the plan's own pace, a finished plan, and the 29th evening
// whose next day hangs on the moon.

extension WirdState {
    /// Every round of a dated khatmah has been read (the plan is done, Home has nothing set).
    public var isKhatmahGoalFinished: Bool {
        guard case let .khatmah(count, _, _, _) = goal else { return false }
        return goalPagesCovered >= count * Quran.pageCount
    }

    /// Pages still unread in a dated khatmah whose finish day is before `day`; nil when the plan
    /// is not a khatmah, is finished, or still has days left.
    public func pagesLeftAfterFinishDay(on day: DayKey) -> Int? {
        guard case let .khatmah(count, _, end, _) = goal, day > end else { return nil }
        let left = count * Quran.pageCount - goalPagesCovered
        return left > 0 ? left : nil
    }
}

extension WirdPlanner {
    /// A new finish day for a khatmah whose day has passed, so the rest is read at about the plan's
    /// own pace: 124 pages left of a 29-day Ramadan khatmah (21 a day), from 1 Shawwal, finish on
    /// 6 Shawwal at 21 a day. `perDay` is the target the moved plan sets for `day`.
    /// Nil unless `goal` is a khatmah past its finish day with pages left.
    public static func keepPaceFinish(for goal: WirdGoal, on day: DayKey,
                                      pagesReadBefore: Int) -> (end: DayKey, perDay: Int)? {
        guard case let .khatmah(count, start, end, _) = goal, day > end else { return nil }
        let remaining = count * Quran.pageCount - pagesReadBefore
        guard remaining > 0 else { return nil }
        let pace = pagesPerDay(khatmahs: count, days: end.days(since: start) + 1)
        let days = max(1, Int((Double(remaining) / Double(pace)).rounded(.up)))
        let newEnd = day.adding(days: days - 1)
        let perDay = target(for: .khatmah(count: count, start: start, end: newEnd), on: day,
                            pagesReadBefore: pagesReadBefore)
        return (newEnd, perDay)
    }
}

extension Season {
    /// The evening of the 29th of a Ramadan the calendar gives 29 days: tonight is Eid night only
    /// if the new moon is sighted, otherwise Ramadan has a 30th day. `afterMaghrib`: the sun has set.
    public func awaitsEidMoon(afterMaghrib: Bool) -> Bool {
        guard afterMaghrib, case let .ramadan(day, length, nil) = self else { return false }
        return length == 29 && day == length
    }
}
