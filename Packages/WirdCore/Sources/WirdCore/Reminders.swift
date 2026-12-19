import Foundation

/// Which reading day an instant belongs to. The day turns at midnight, or at the Fajr of the
/// instant's own civil day, so a reminder days ahead is judged by its own date's reset rather
/// than by today's.
public struct ReadingDayRule: Sendable {
    public var location: PrayerLocation
    public var method: PrayerMethod
    public var resetsAtFajr: Bool

    public init(location: PrayerLocation, method: PrayerMethod, resetsAtFajr: Bool) {
        self.location = location; self.method = method; self.resetsAtFajr = resetsAtFajr
    }

    public func day(at date: Date) -> DayKey {
        let tz = location.timeZone
        let civil = DayKey(date, timeZone: tz)
        guard resetsAtFajr else { return civil }
        guard let fajr = PrayerCalculator.times(on: civil, at: location, method: method)?.fajr else {
            // No Fajr that day (polar summer or winter): the app's own 04:00 fallback reset.
            return WirdClock(timeZone: tz, resetMinute: 4 * 60).day(for: date)
        }
        return date < fajr ? civil.previous : civil
    }
}

/// One local reminder, worked out without any iOS API so it can be tested on Linux.
public struct PlannedReminder: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// A prayer's time, with the pages to read after it (0 = say nothing about pages).
        case prayer(PrayerSlot, pages: Int)
        /// The evening nudge for a reading day that still has pages waiting.
        case wird
    }

    public let id: String
    public let kind: Kind
    public let date: Date
}

/// The settings the reminders depend on (a plain copy of the app's own).
public struct ReminderOptions: Equatable, Sendable {
    public var location: PrayerLocation
    public var method: PrayerMethod
    public var hanafiAsr: Bool
    public var prayerReminders: Bool
    public var splitAfterPrayers: Bool
    public var readingSlots: Set<PrayerSlot>
    public var scheduledGoal: WirdGoal?
    public var resetsAtFajr: Bool

    public init(location: PrayerLocation, method: PrayerMethod, hanafiAsr: Bool, prayerReminders: Bool,
                splitAfterPrayers: Bool, readingSlots: Set<PrayerSlot>, scheduledGoal: WirdGoal?, resetsAtFajr: Bool) {
        self.location = location; self.method = method; self.hanafiAsr = hanafiAsr
        self.prayerReminders = prayerReminders; self.splitAfterPrayers = splitAfterPrayers
        self.readingSlots = readingSlots; self.scheduledGoal = scheduledGoal; self.resetsAtFajr = resetsAtFajr
    }
}

/// The five prayers (with the pages to read after each one) and a gentle evening nudge, for the
/// days ahead. iOS keeps at most 64 pending notifications, so the app plans a week and replans
/// whenever it opens or something changes.
public enum ReminderPlanner {
    /// A little space after the adhan; Maghrib's shorter prayer gets a shorter delay. Each delay
    /// is cut short where the prayer's time is shorter (see `PrayerTimesDay.reminder`).
    public static let prayerDelay: [PrayerSlot: TimeInterval] = [.fajr: 20 * 60, .dhuhr: 20 * 60, .asr: 20 * 60, .maghrib: 10 * 60, .isha: 20 * 60]

    public static func plan(_ o: ReminderOptions, state: WirdState, hijri: HijriCalendar, now: Date, days: Int = 7) -> [PlannedReminder] {
        let rule = ReadingDayRule(location: o.location, method: o.method, resetsAtFajr: o.resetsAtFajr)
        let civilToday = DayKey(now, timeZone: o.location.timeZone)

        var cache: [DayKey: PrayerTimesDay?] = [:]
        func times(_ day: DayKey) -> PrayerTimesDay? {
            if let cached = cache[day] { return cached }
            let t = PrayerCalculator.times(on: day, at: o.location, method: o.method, hanafiAsr: o.hanafiAsr,
                                           inRamadan: hijri.date(for: day).month == HijriDate.ramadan)
            cache[day] = t
            return t
        }

        /// Whether a reading day still waits for pages, and its split over the chosen prayers.
        func reading(_ day: DayKey) -> (needed: Bool, split: [Int]) {
            let record = state.existingRecord(for: day)
            let target: Int
            if let scheduled = o.scheduledGoal, case let .khatmah(_, start, _, _) = scheduled, day >= start {
                target = WirdPlanner.target(for: scheduled, on: day, pagesReadBefore: 0)
            } else {
                let pagesReadBefore = max(0, state.goalPagesRead - (record?.pages.count ?? 0))
                target = record?.target ?? WirdPlanner.target(for: state.goal, on: day, pagesReadBefore: pagesReadBefore)
            }
            let needed = target > 0 && record?.isComplete != true && !state.pausedDays.contains(day)
            return (needed, WirdPlanner.prayerSplit(target, over: o.readingSlots))
        }

        var out: [PlannedReminder] = []
        // Start from yesterday's prayers, not today's: after midnight, yesterday's Isha (and the
        // nudge after it) can still be ahead, in high-latitude summers especially. Everything is
        // then filtered by its own fire time, so nothing already past is scheduled.
        for offset in -1..<days {
            let day = civilToday.adding(days: offset)
            guard let t = times(day) else { continue }
            // The prayer record of `day` owns its five prayers, Isha after midnight included.
            let record = state.existingRecord(for: day)
            if o.prayerReminders {
                for (i, slot) in PrayerSlot.obligatory.enumerated() {
                    // A prayer already ticked (by hand or through a pause) needs no reminder.
                    if record?.prayers.contains(slot) == true { continue }
                    // Kept inside the prayer's own time (Isha's ends at the next day's Fajr).
                    guard let fire = t.reminder(for: slot, delay: prayerDelay[slot] ?? 20 * 60,
                                                nextFajr: times(day.next)?.fajr),
                          fire > now else { continue }
                    // Pages follow a prayer only while its own reading day lasts. Under a midnight
                    // reset an Isha after midnight falls in the next reading day, so it goes out
                    // as a plain prayer reminder rather than offering pages from a day that ended.
                    var pages = 0
                    if o.splitAfterPrayers, rule.day(at: fire) == day {
                        let r = reading(day)
                        if r.needed { pages = r.split[i] }
                    }
                    out.append(PlannedReminder(id: "prayer-\(day)-\(slot.rawValue)", kind: .prayer(slot, pages: pages), date: fire))
                }
            }
            // The evening nudge is only meaningful while its reading day is still open and waiting
            // for pages; one that would land after the day turned is dropped.
            let nudge = t.isha.addingTimeInterval(60 * 60)
            if nudge > now, rule.day(at: nudge) == day, reading(day).needed {
                out.append(PlannedReminder(id: "wird-\(day)", kind: .wird, date: nudge))
            }
        }
        return out
    }
}
