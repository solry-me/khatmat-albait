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
        case night(number: Int)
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
    public var readingReminders: Bool
    public var nightReminderMinute: Int?
    public var splitAfterPrayers: Bool
    public var readingSlots: Set<PrayerSlot>
    public var scheduledGoal: WirdGoal?
    public var resetsAtFajr: Bool

    public init(location: PrayerLocation, method: PrayerMethod, hanafiAsr: Bool, prayerReminders: Bool,
                splitAfterPrayers: Bool, readingSlots: Set<PrayerSlot>, scheduledGoal: WirdGoal?, resetsAtFajr: Bool,
                readingReminders: Bool = true, nightReminderMinute: Int? = nil) {
        self.nightReminderMinute = nightReminderMinute
        self.readingReminders = readingReminders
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

    /// Home and the notification queue use the same five amounts, in obligatory prayer order.
    /// The current reading window lasts through the prayer, even after the alert or prayer tick.
    /// Earlier tiles retain the original plan. A prayer logged early has no upcoming reminder.
    public static func prayerSplit(target: Int, remaining: Int, options: ReminderOptions,
                                   day: DayKey, times: PrayerTimesDay, nextFajr: Date?,
                                   now: Date, prayed: Set<PrayerSlot>) -> [Int] {
        let all = PrayerSlot.obligatory
        guard options.splitAfterPrayers else { return Array(repeating: 0, count: all.count) }
        var selected = options.readingSlots.intersection(all)
        if selected.isEmpty { selected = Set(all) }
        let current = times.current(at: now)
        let reset = options.resetsAtFajr
            ? nextFajr ?? WirdClock(timeZone: options.location.timeZone, resetMinute: 4 * 60).start(of: day.next)
            : day.next.startDate(in: options.location.timeZone)
        var live = Set<PrayerSlot>()
        var amounts = WirdPlanner.prayerSplit(target, over: selected)
        for (i, slot) in all.enumerated() where selected.contains(slot) {
            if slot == current {
                live.insert(slot)
            } else if let start = times.time(slot), start > now {
                amounts[i] = 0
                guard !prayed.contains(slot),
                      let fire = times.reminder(for: slot, delay: prayerDelay[slot] ?? 0, nextFajr: nextFajr),
                      fire < reset else { continue }
                live.insert(slot)
            }
        }
        guard !live.isEmpty else { return amounts }
        let split = WirdPlanner.prayerSplit(remaining, over: live)
        for (i, slot) in all.enumerated() where live.contains(slot) { amounts[i] = split[i] }
        return amounts
    }

    /// Night N precedes Ramadan day N. Search forward from Isha in the prayer city's
    /// clock so both evening and pre-dawn choices work, even when Isha is after midnight.
    private static func nightReminder(minute: Int, evening: DayKey, isha: Date, fajr: Date,
                                      hijri: HijriCalendar) -> PlannedReminder? {
        let date = hijri.date(for: evening.next)
        guard date.month == HijriDate.ramadan, date.day >= 21, (0..<1440).contains(minute) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = hijri.timeZone
        let match = DateComponents(hour: minute / 60, minute: minute % 60, second: 0)
        guard let fire = calendar.nextDate(after: isha.addingTimeInterval(-1), matching: match,
                                           matchingPolicy: .strict, repeatedTimePolicy: .first),
              fire >= isha, fire < fajr else { return nil }
        return PlannedReminder(id: "night-\(date.year)-\(date.day)", kind: .night(number: date.day), date: fire)
    }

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

        func pagesLeft(_ day: DayKey) -> Int {
            let record = state.existingRecord(for: day)
            let target: Int
            if let scheduled = o.scheduledGoal, case let .khatmah(_, start, _, _) = scheduled, day >= start {
                // Activation starts a fresh round (startFreshRound), so nothing carries over
                // from the warm-up (r28 #7).
                target = WirdPlanner.target(for: scheduled, on: day, pagesReadBefore: 0)
            } else {
                // Confirming paper reading leaves today's fixed wird untouched. Future
                // days naturally get a zero target once the whole plan is covered.
                target = record?.target ?? WirdPlanner.target(for: state.goal, on: day, pagesReadBefore: state.goalPagesCovered)
            }
            guard !state.pausedDays.contains(day), record?.isComplete != true else { return 0 }
            return max(0, target - (record?.pages.count ?? 0))
        }

        var out: [PlannedReminder] = []
        // Start from yesterday's prayers, not today's: after midnight, yesterday's Isha (and the
        // nudge after it) can still be ahead, in high-latitude summers especially. Everything is
        // then filtered by its own fire time, so nothing already past is scheduled.
        for offset in -1..<days {
            let day = civilToday.adding(days: offset)
            guard let t = times(day) else { continue }
            if let minute = o.nightReminderMinute, let fajr = times(day.next)?.fajr,
               let reminder = nightReminder(minute: minute, evening: day, isha: t.isha, fajr: fajr, hijri: hijri),
               reminder.date > now {
                out.append(reminder)
            }
            // The prayer record of `day` owns its five prayers, Isha after midnight included.
            let record = state.existingRecord(for: day)
            let left = o.readingReminders ? pagesLeft(day) : 0
            if o.prayerReminders {
                let nextFajr = times(day.next)?.fajr
                for (i, slot) in PrayerSlot.obligatory.enumerated() {
                    guard record?.prayers.contains(slot) != true,
                          let fire = t.reminder(for: slot, delay: prayerDelay[slot] ?? 0, nextFajr: nextFajr),
                          fire > now else { continue }
                    // The app may stay closed until the alert. Project Home's split at that
                    // prayer, not at scheduling time. Each new page rebuilds the queue.
                    let pages = left > 0 && rule.day(at: fire) == day
                        ? prayerSplit(target: record?.target ?? left, remaining: left, options: o, day: day,
                                      times: t, nextFajr: nextFajr, now: fire, prayed: record?.prayers ?? [])[i]
                        : 0
                    out.append(PlannedReminder(id: "prayer-\(day)-\(slot.rawValue)", kind: .prayer(slot, pages: pages), date: fire))
                }
            }
            // The evening nudge is only meaningful while its reading day is still open and waiting
            // for pages; one that would land after the day turned is dropped.
            let nudge = t.isha.addingTimeInterval(60 * 60)
            if nudge > now, rule.day(at: nudge) == day, left > 0 {
                out.append(PlannedReminder(id: "wird-\(day)", kind: .wird, date: nudge))
            }
        }
        return out
    }
}
