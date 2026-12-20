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
    /// The pace of the lighter way to finish a khatmah whose day has passed: «نحو ٥ صفحات يوميًا».
    public static let lightPace = 5

    /// A new finish day for a khatmah whose day has passed, so the rest is read at about the plan's
    /// own pace: 124 pages left of a 29-day Ramadan khatmah (21 a day), from 1 Shawwal, finish on
    /// 6 Shawwal at 21 a day. `perDay` is the target the moved plan sets for `day`.
    /// Nil unless `goal` is a khatmah past its finish day with pages left.
    public static func keepPaceFinish(for goal: WirdGoal, on day: DayKey,
                                      pagesReadBefore: Int) -> (end: DayKey, perDay: Int)? {
        guard case let .khatmah(count, start, end, _) = goal else { return nil }
        let pace = pagesPerDay(khatmahs: count, days: end.days(since: start) + 1)
        return finish(for: goal, on: day, pagesReadBefore: pagesReadBefore, pace: pace)
    }

    /// The lighter way to finish the same khatmah: every round still in the plan, at about
    /// `lightPace` pages a day, so the finish day moves later (124 pages from 1 Shawwal: 25 Shawwal
    /// at 5 a day). Two rounds keep both rounds; only the date and the pace change (r36 #3).
    /// Nil when it would not lighten the load (a few pages left finish in a day either way).
    public static func lighterFinish(for goal: WirdGoal, on day: DayKey,
                                     pagesReadBefore: Int) -> (end: DayKey, perDay: Int)? {
        guard let keep = keepPaceFinish(for: goal, on: day, pagesReadBefore: pagesReadBefore),
              let light = finish(for: goal, on: day, pagesReadBefore: pagesReadBefore, pace: lightPace),
              light.perDay < keep.perDay, light.end > keep.end else { return nil }
        return light
    }

    /// The finish day that reads the rest of a passed khatmah at about `pace` pages a day.
    private static func finish(for goal: WirdGoal, on day: DayKey, pagesReadBefore: Int,
                               pace: Int) -> (end: DayKey, perDay: Int)? {
        guard case let .khatmah(count, start, end, _) = goal, day > end else { return nil }
        let remaining = count * Quran.pageCount - pagesReadBefore
        guard remaining > 0 else { return nil }
        let days = max(1, Int((Double(remaining) / Double(max(1, pace))).rounded(.up)))
        let newEnd = day.adding(days: days - 1)
        let perDay = target(for: .khatmah(count: count, start: start, end: newEnd), on: day,
                            pagesReadBefore: pagesReadBefore)
        return (newEnd, perDay)
    }
}

extension Season {
    /// Use the season of the evening that began this night, including after midnight.
    public func awaitsEidMoon(afterMaghrib: Bool) -> Bool {
        guard afterMaghrib, case .ramadan(day: 29, length: _, tonight: _) = self else { return false }
        return true
    }
}
