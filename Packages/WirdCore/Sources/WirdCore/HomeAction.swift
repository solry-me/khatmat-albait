import Foundation

/// What Home's one big button does. It follows the day, as the plan does (pray, then read that prayer's
/// pages): at a prayer's time, a pause for it; once it's ticked, or between sunrise and Dhuhr, back to the
/// reading while pages are left. Without the lock a pause is only a timer, so there the reading leads once the prayer's own time
/// has gone by: whoever set the app up late on the first night came Home to read and was offered a countdown.
public enum HomeAction: Hashable, Sendable {
    /// A pause has run out: say whether this prayer was prayed.
    case confirm(PrayerSlot)
    /// A pause is running: back to it.
    case pauseRunning
    /// A finished plan with nothing due: the next step is the light wird, so it is the day's one big button (a vague
    /// «متابعة القراءة» led, the real step sat small).
    case lightWird
    case read
    /// A pause, for the prayer whose time it is until it's ticked.
    case pause(PrayerSlot?)

    /// - Parameters:
    ///   - record: today's; `current`: the prayer whose time it is, and `prayed` those ticked on its day.
    ///   - active: the pause running now; `pending`: one that ended and waits for an answer.
    ///   - pauseLeads: a pause does something for the prayer now: it locks the chosen apps, or the prayer has just come.
    public static func next(state: WirdState, today: DayKey, record: DayRecord,
                            current: PrayerSlot?, prayed: Set<PrayerSlot>,
                            active: PrayerPause?, pending: PrayerPause?, pauseLeads: Bool = true) -> HomeAction {
        if let slot = pending?.slot { return .confirm(slot) }
        if active != nil || pending != nil { return .pauseRunning }
        if !pauseLeads, !state.pausedDays.contains(today), record.target > 0, !record.isComplete { return .read }
        if let current, !prayed.contains(current) { return .pause(current) }
        guard !state.pausedDays.contains(today) else { return .pause(nil) }
        if record.target == 0 { return state.isKhatmahGoalFinished ? .lightWird : .pause(nil) }
        return record.isComplete ? .pause(nil) : .read
    }
}
