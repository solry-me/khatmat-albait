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

    /// Settings shows `offered` as the goal in force: the one waiting for Ramadan, or the one being read. A khatmah
    /// read to its end is neither. It stayed ticked, and pressing what is ticked changes nothing, so whoever
    /// finished one early in Ramadan couldn't plan a second.
    public func follows(_ offered: WirdGoal, waiting: WirdGoal?, hijri: HijriCalendar) -> Bool {
        if waiting == nil, isKhatmahGoalFinished { return false }
        return (waiting ?? goal).matchesGoalChoice(offered, hijri: hijri)
    }

    /// The original Eid offer closes once either finish is accepted, even if that date passes too.
    public func ramadanLeftover(on day: DayKey, season: Season) -> Int? {
        guard goal.acceptedPace == nil else { return nil }
        switch season {
        case .eid, .shawwal: return pagesLeftAfterFinishDay(on: day)
        default: return nil
        }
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
        let pace = goal.acceptedPace ?? pagesPerDay(khatmahs: count, days: end.days(since: start) + 1)
        return finish(for: goal, on: day, pagesReadBefore: pagesReadBefore, pace: pace)
    }

    /// The lighter way to finish the same khatmah: every round still in the plan, at about
    /// `lightPace` pages a day, so the finish day moves later (124 pages from 1 Shawwal: 25 Shawwal
    /// at 5 a day). Two rounds keep both rounds; only the date and the pace change (r36 #3).
    /// Use the lowest whole pace that still finishes before next Ramadan's goal choices open.
    /// Nil when that would no longer lighten the load.
    public static func lighterFinish(for goal: WirdGoal, on day: DayKey, pagesReadBefore: Int,
                                     hijri: HijriCalendar = HijriCalendar()) -> (end: DayKey, perDay: Int)? {
        // Anchor the limit to the plan's Ramadan. A different sighting may still put the
        // first day of the extension in Ramadan, or the reader may return a year later.
        guard case let .khatmah(count, start, _, _) = goal,
              let keep = keepPaceFinish(for: goal, on: day, pagesReadBefore: pagesReadBefore),
              let next = hijri.ramadan(ofHijriYear: hijri.date(for: start).year + 1) else { return nil }
        let days = next.start.days(since: day) - HijriCalendar.ramadanLeadDays
        guard days > 0 else { return nil }
        let remaining = count * Quran.pageCount - pagesReadBefore
        let pace = max(lightPace, (remaining + days - 1) / days)
        guard let light = finish(for: goal, on: day, pagesReadBefore: pagesReadBefore, pace: pace),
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
