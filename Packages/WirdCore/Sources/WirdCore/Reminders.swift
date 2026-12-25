import Foundation

/// Which reading day an instant belongs to. The day turns at midnight, or at the Fajr of the
/// instant's own civil day, so a reminder days ahead is judged by its own date's reset rather
/// than by today's.
public struct ReadingDayRule: Sendable {
    public var location: PrayerLocation
    public var method: PrayerMethod
    public var hijri: HijriCalendar
    public var resetsAtFajr: Bool

    public init(location: PrayerLocation, method: PrayerMethod, hijri: HijriCalendar, resetsAtFajr: Bool) {
        self.location = location; self.method = method; self.hijri = hijri; self.resetsAtFajr = resetsAtFajr
    }

    public func day(at date: Date) -> DayKey {
        let tz = location.timeZone
        let civil = DayKey(date, timeZone: tz)
        guard resetsAtFajr else { return civil }
        guard let fajr = PrayerCalculator.times(on: civil, at: location, method: method, inRamadan: hijri.isRamadan(civil))?.fajr else {
            return WirdClock(timeZone: tz, resetMinute: WirdClock.resetMinuteWithoutFajr).day(for: date)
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
        /// The evening before Ramadan, in place of its nudge, for a khatmah waiting to begin with it.
        case ramadanEve
        /// After the last planned prayer reminder (or reading nudge, with no prayers on): open the app
        /// so the reminders carry on.
        case reopen
    }

    public let id: String
    public let kind: Kind
    public let date: Date
    /// The day a prayer belongs to (Isha after midnight is still the evening's); nil for the rest.
    public var day: DayKey? = nil
    /// Without a sound, and without lighting the screen: Friday's Dhuhr, whose reminder comes in the khutbah.
    public var quiet = false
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
    /// Pages set by hand for each prayer (nil = shared out evenly).
    public var shares: [PrayerSlot: Int]?
    /// The day the person last had the app in front of them (nil: not known, and counted as today).
    public var openedOn: DayKey?

    public init(location: PrayerLocation, method: PrayerMethod, hanafiAsr: Bool, prayerReminders: Bool,
                splitAfterPrayers: Bool, readingSlots: Set<PrayerSlot>, scheduledGoal: WirdGoal?, resetsAtFajr: Bool,
                readingReminders: Bool = true, nightReminderMinute: Int? = nil, shares: [PrayerSlot: Int]? = nil,
                openedOn: DayKey? = nil) {
        self.openedOn = openedOn
        self.shares = shares
        self.nightReminderMinute = nightReminderMinute
        self.readingReminders = readingReminders
        self.location = location; self.method = method; self.hanafiAsr = hanafiAsr
        self.prayerReminders = prayerReminders; self.splitAfterPrayers = splitAfterPrayers
        self.readingSlots = readingSlots; self.scheduledGoal = scheduledGoal; self.resetsAtFajr = resetsAtFajr
    }
}

/// The five prayers (with the pages to read after each one) and a gentle evening nudge, for the
/// days ahead. iOS keeps at most 64 pending notifications, so the app plans the nudges for a week,
/// every night left of the last ten, the prayers for as many days as the rest of the room allows,
/// and replans whenever it opens or something changes.
public enum ReminderPlanner {
    /// The most requests the app hands iOS: its limit of 64 less a small margin.
    public static let requestCap = 60
    /// Reading is asked for this many days, the one the app was last opened on among them.
    public static let readingDays = 7
    /// How long after the last planned daily reminder the "open the app" notice comes, at the least.
    public static let reopenDelay: TimeInterval = 30 * 60
    /// Where that is in the night, it comes at this hour the next morning.
    public static let reopenMorningHour = 10
    /// Prayers, and the nights beside them, are never planned further ahead than this (and a place with no prayer
    /// times cannot keep the search going).
    public static let maxPrayerDays = 30
    /// The nights when the prayers' reminders are off: there is room for them all, and the app may not be opened again
    /// before they come. Enough for whoever turns them on when Ramadan is first offered (`ramadanLeadDays`), and short
    /// of ringing at 02:30 a year later.
    public static let maxNightDays = 90
    /// The latest the evening nudge comes, on the prayer city's clock: an hour before a day that turns
    /// at midnight. An hour after Isha is past midnight in a high summer (Isha at 23:56 in Dunedin in
    /// December): dropped for weeks with the midnight reset, and ringing at 00:56 with the Fajr one.
    public static let latestNudgeHour = 23
    /// The nudge where the sun gives no prayer times at all (far north or south, for weeks).
    public static let nudgeHourWithoutTimes = 21
    /// How far the nudge keeps from a prayer's reminder.
    public static let nudgeGap: TimeInterval = 15 * 60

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
            ? nextFajr ?? WirdClock(timeZone: options.location.timeZone, resetMinute: WirdClock.resetMinuteWithoutFajr).start(of: day.next)
            : day.next.startDate(in: options.location.timeZone)
        var live = Set<PrayerSlot>()
        var amounts = WirdPlanner.prayerSplit(target, over: selected, shares: options.shares)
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
        let split = WirdPlanner.prayerSplit(remaining, over: live, shares: options.shares)
        for (i, slot) in all.enumerated() where live.contains(slot) { amounts[i] = split[i] }
        return amounts
    }

    /// Home's row: the same five amounts, but a prayer already past shows none. Its planned pages and what is left
    /// today never added up (٥+٥+٧+٧+٧ beside «المتبقّي: ٢١»). The tiles of now and later share what is left, so the
    /// row always sums to the day's remainder.
    public static func livePrayerSplit(target: Int, remaining: Int, options: ReminderOptions,
                                       day: DayKey, times: PrayerTimesDay, nextFajr: Date?,
                                       now: Date, prayed: Set<PrayerSlot>) -> [Int] {
        let split = prayerSplit(target: target, remaining: remaining, options: options, day: day, times: times,
                                nextFajr: nextFajr, now: now, prayed: prayed)
        let current = times.current(at: now)
        return zip(PrayerSlot.obligatory, split).map { slot, pages in
            guard slot != current, let start = times.time(slot), start <= now else { return pages }
            return 0
        }
    }

    /// The free week's notice: two days before it ends, ahead of the 24 hours Apple wants for cancelling. Between 22:00 and
    /// 09:00 it goes to the 20:00 before that, never later.
    public static func trialNotice(ends: Date, in zone: TimeZone) -> Date {
        let notice = ends.addingTimeInterval(-48 * 3600), day = DayKey(notice, timeZone: zone)
        func at(_ hour: Int, _ day: DayKey) -> Date { WirdClock(timeZone: zone, resetMinute: hour * 60).start(of: day) }
        if notice < at(9, day) { return at(20, day.previous) }
        return notice < at(22, day) ? notice : at(20, day)
    }

    /// A reminder's instant as iOS wants it. The calendar goes with the parts: they carry a Gregorian
    /// year, and a phone set to Saudi Arabia counts in Umm al-Qura's, where 2027 is centuries away.
    public static func triggerComponents(for date: Date, timeZone: TimeZone) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        parts.calendar = calendar
        parts.timeZone = timeZone
        return parts
    }

    /// How long after Isha's adhan the evening nudge comes: an hour, and two on the evenings that may have Taraweeh, from
    /// the one before 1 Ramadan to the last day's (whose night is the 30th if the moon isn't seen). An hour after the
    /// adhan it came in the middle of that prayer.
    public static func nudgeDelay(on day: DayKey, hijri: HijriCalendar) -> TimeInterval {
        (hijri.isRamadan(day) || hijri.isRamadan(day.next) ? 2 : 1) * 60 * 60
    }

    /// Whether a reminder that comes while the app is open is shown over it. Not the evening's, nor the one before Ramadan
    /// that takes its place: it asks for the app to be opened, and came over the pages being read.
    public static func showsOverOpenApp(_ id: String) -> Bool { !id.hasPrefix("wird-") && !id.hasPrefix("ramadan-eve-") }
    /// Of those, the one kept in the phone's list for later: the line before Ramadan comes once a year, and whoever was
    /// reading at that minute never had it.
    public static func waitsInTheList(_ id: String) -> Bool { id.hasPrefix("ramadan-eve-") }

    /// The evening nudge: `nudgeDelay` after Isha, or by `latestNudgeHour` where Isha is late, but after
    /// Maghrib while its day lasts (the sun can set close to midnight).
    ///
    /// `besidePrayers`: the prayers' reminders are on, and the nudge keeps `nudgeGap` from them (London's Isha is
    /// near 23:00 in June). By the prayers' times alone, ticked or not and rung or not: planned again just after
    /// Isha's had rung, the nudge would fall back to a time already past, and never come.
    static func nudgeTime(on day: DayKey, times: PrayerTimesDay?, rule: ReadingDayRule, besidePrayers: Bool = false,
                          nextFajr: Date? = nil) -> Date {
        func at(_ hour: Int) -> Date { WirdClock(timeZone: rule.location.timeZone, resetMinute: hour * 60).start(of: day) }
        guard let times else { return at(nudgeHourWithoutTimes) }
        let evening = min(times.isha.addingTimeInterval(nudgeDelay(on: day, hijri: rule.hijri)), at(latestNudgeHour))
        let afterMaghrib = times.maghrib.addingTimeInterval(prayerDelay[.maghrib] ?? 0)
        var nudge = evening < afterMaghrib && rule.day(at: afterMaghrib) == day ? afterMaghrib : evening
        guard besidePrayers else { return nudge }
        for slot in PrayerSlot.obligatory {
            guard let alert = times.reminder(for: slot, delay: prayerDelay[slot] ?? 0, nextFajr: nextFajr),
                  abs(alert.timeIntervalSince(nudge)) < nudgeGap else { continue }
            // After it, or before it where the day would have turned by then (Maghrib at 23:50, a day that ends at midnight).
            let later = alert.addingTimeInterval(nudgeGap)
            nudge = rule.day(at: later) == day ? later : alert.addingTimeInterval(-nudgeGap)
        }
        return nudge
    }

    /// Whether the night that begins this evening is one of Ramadan's last ten.
    private static func isLastTen(_ evening: DayKey, _ hijri: HijriCalendar) -> Bool {
        let date = hijri.date(for: evening.next)
        return date.month == HijriDate.ramadan && date.day >= 21
    }

    /// Night N precedes Ramadan day N. Search forward from Isha in the prayer city's
    /// clock so both evening and pre-dawn choices work, even when Isha is after midnight.
    private static func nightReminder(minute: Int, evening: DayKey, isha: Date, fajr: Date,
                                      hijri: HijriCalendar) -> PlannedReminder? {
        guard isLastTen(evening, hijri), (0..<1440).contains(minute) else { return nil }
        let date = hijri.date(for: evening.next)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = hijri.timeZone
        let match = DateComponents(hour: minute / 60, minute: minute % 60, second: 0)
        guard let fire = calendar.nextDate(after: isha.addingTimeInterval(-1), matching: match,
                                           matchingPolicy: .strict, repeatedTimePolicy: .first),
              fire >= isha, fire < fajr else { return nil }
        return PlannedReminder(id: "night-\(date.year)-\(date.day)", kind: .night(number: date.day), date: fire)
    }

    /// The notice's time, or the next morning where that is in the night: in Dunedin Isha's reminder is at 23:33 in early
    /// February and after midnight in December, and the notice came at 00:03 or 00:50.
    private static func noticeTime(_ fire: Date, in zone: TimeZone) -> Date {
        let day = DayKey(fire, timeZone: zone)
        let morning = WirdClock(timeZone: zone, resetMinute: reopenMorningHour * 60)
        if fire < morning.start(of: day) { return morning.start(of: day) }
        let night = WirdClock(timeZone: zone, resetMinute: latestNudgeHour * 60).start(of: day)
        return fire < night ? fire : morning.start(of: day.next)
    }

    /// `days` covers the nudges (they follow each day's progress). With a `budget` (the requests iOS
    /// may still take), the nights left of the last ten are all planned first: at a week ahead, someone
    /// who last opened the app on the 18th never heard of the 27th. Prayer reminders carry on past
    /// `days` too, whole days only, while they fit, and a last notice after them (after the nudges
    /// when prayers are off) asks for the app to be opened so they continue. The count comes from the
    /// plan itself, so fewer nudges leave prayers more days. Pages are asked for in the week after the app was
    /// last opened (`ReminderOptions.openedOn`), and `days` never adds to it.
    public static func plan(_ o: ReminderOptions, state: WirdState, hijri: HijriCalendar, now: Date, days: Int = 7,
                            budget: Int? = nil) -> [PlannedReminder] {
        let rule = ReadingDayRule(location: o.location, method: o.method, hijri: hijri, resetsAtFajr: o.resetsAtFajr)
        let civilToday = DayKey(now, timeZone: o.location.timeZone)
        let opened = o.openedOn ?? civilToday

        var cache: [DayKey: PrayerTimesDay?] = [:]
        func times(_ day: DayKey) -> PrayerTimesDay? {
            if let cached = cache[day] { return cached }
            let t = PrayerCalculator.times(on: day, at: o.location, method: o.method, hanafiAsr: o.hanafiAsr,
                                           inRamadan: hijri.isRamadan(day))
            cache[day] = t
            return t
        }

        /// The pages still due on `day`, and whether the prayers' reminders name them: a day grown past twice the plan's
        /// pace is a number no one could read after a prayer (604 after Isha on Ramadan's last day), only a reproach.
        func pagesLeft(_ day: DayKey) -> (count: Int, named: Bool) {
            // Nothing asks for pages on Eid's three days, whatever Ramadan left, nor of someone who hasn't come back in a
            // week: iOS running the app out of sight planned another week each time.
            guard o.readingReminders, !hijri.isEid(day), day.days(since: opened) < readingDays else { return (0, false) }
            let record = state.existingRecord(for: day)
            var goal = state.goal
            let target: Int
            if let scheduled = o.scheduledGoal, case let .khatmah(_, start, _, _) = scheduled, day >= start {
                // Activation starts a fresh round (startFreshRound), so nothing carries over from the warm-up.
                goal = scheduled
                target = WirdPlanner.target(for: scheduled, on: day, pagesReadBefore: 0)
            } else {
                // Confirming paper reading leaves today's fixed wird untouched. Future
                // days naturally get a zero target once the whole plan is covered.
                target = record?.target ?? WirdPlanner.target(for: goal, on: day, pagesReadBefore: state.goalPagesCovered)
            }
            guard !state.pausedDays.contains(day), record?.isComplete != true else { return (0, false) }
            return (max(0, target - (record?.pages.count ?? 0)), WirdPlanner.pace(of: goal).map { target <= 2 * $0 } ?? true)
        }

        func evening(of day: DayKey) -> Date {
            nudgeTime(on: day, times: times(day), rule: rule, besidePrayers: o.prayerReminders, nextFajr: times(day.next)?.fajr)
        }

        var out: [PlannedReminder] = []
        // Start from yesterday's prayers, not today's: after midnight, yesterday's Isha (and the
        // nudge after it) can still be ahead, in high-latitude summers especially. Everything is
        // then filtered by its own fire time, so nothing already past is scheduled.
        if let minute = o.nightReminderMinute {
            for offset in -1..<(budget == nil ? days : max(days, o.prayerReminders ? maxPrayerDays : maxNightDays)) {
                let evening = civilToday.adding(days: offset)
                guard isLastTen(evening, hijri), let t = times(evening), let fajr = times(evening.next)?.fajr,
                      let reminder = nightReminder(minute: minute, evening: evening, isha: t.isha, fajr: fajr, hijri: hijri),
                      reminder.date > now else { continue }
                out.append(reminder)
            }
        }
        // Before the prayers as well, and however far ahead: set up in January and not opened again, the app has fallen
        // silent weeks before the khatmah it was set up for.
        var ramadanEve: DayKey?
        if o.readingReminders, case let .khatmah(_, start, _, _)? = o.scheduledGoal, hijri.isRamadan(start) {
            let eve = start.previous
            let fire = evening(of: eve)
            if fire > now {
                ramadanEve = eve
                out.append(PlannedReminder(id: "ramadan-eve-\(start)", kind: .ramadanEve, date: fire))
            }
        }
        let lastOffset = budget != nil && o.prayerReminders ? max(days, maxPrayerDays) : days
        for offset in -1..<lastOffset {
            // Past `days` only the prayers are planned.
            let extra = offset >= days
            let day = civilToday.adding(days: offset)
            let t = times(day)
            // The prayer record of `day` owns its five prayers, Isha after midnight included.
            let record = state.existingRecord(for: day)
            let (left, named) = pagesLeft(day)
            var prayers: [PlannedReminder] = []
            if o.prayerReminders, let t {
                let nextFajr = times(day.next)?.fajr
                for (i, slot) in PrayerSlot.obligatory.enumerated() {
                    guard record?.prayers.contains(slot) != true,
                          let fire = t.reminder(for: slot, delay: prayerDelay[slot] ?? 0, nextFajr: nextFajr),
                          fire > now else { continue }
                    // The app may stay closed until the alert. Project Home's split at that
                    // prayer, not at scheduling time. Each new page rebuilds the queue.
                    let pages = left > 0 && named && rule.day(at: fire) == day
                        ? prayerSplit(target: record?.target ?? left, remaining: left, options: o, day: day,
                                      times: t, nextFajr: nextFajr, now: fire, prayed: record?.prayers ?? [])[i]
                        : 0
                    prayers.append(PlannedReminder(id: "prayer-\(day)-\(slot.rawValue)", kind: .prayer(slot, pages: pages), date: fire, day: day,
                                                   quiet: slot == .dhuhr && day.weekday == DayKey.friday))
                }
            }
            // A further day goes in whole, with room left for the closing notice, or not at all.
            if extra, let budget, out.count + prayers.count + 1 > budget { break }
            out += prayers
            // The evening nudge is only meaningful while its reading day is still open and waiting
            // for pages; one that would land after the day turned is dropped.
            let nudge = evening(of: day)
            if !extra, nudge > now, rule.day(at: nudge) == day, left > 0, day != ramadanEve {
                out.append(PlannedReminder(id: "wird-\(day)", kind: .wird, date: nudge, day: day))
            }
        }
        guard let budget else { return out }
        let notice = o.prayerReminders || o.readingReminders ? 1 : 0
        out = Array(out.prefix(max(0, budget - notice)))
        // The notice follows the last prayer, even with a night of the last ten still ahead of it:
        // the prayers stop there. With none planned, it follows the last nudge.
        let prayers = out.filter { if case .prayer = $0.kind { return true } else { return false } }
        var daily = prayers.isEmpty ? out.filter { $0.kind == .wird } : prayers
        // Or the last of the week, already rung: iOS may run the app between the two.
        if daily.isEmpty, let end = (0..<readingDays).reversed().map({ opened.adding(days: $0) }).first(where: { pagesLeft($0).count > 0 }) {
            daily = [PlannedReminder(id: "wird-\(end)", kind: .wird, date: evening(of: end), day: end)]
        }
        if budget > 0, let last = daily.max(by: { $0.date < $1.date }) {
            // No sooner after Isha than the evening's nudge: in Ramadan it came during Taraweeh.
            let evening = last.day.flatMap { day in times(day)?.isha.addingTimeInterval(nudgeDelay(on: day, hijri: hijri)) }
            let fire = noticeTime(max(last.date.addingTimeInterval(reopenDelay), evening ?? .distantPast), in: o.location.timeZone)
            if fire > now { out.append(PlannedReminder(id: "reopen-\(DayKey(fire, timeZone: o.location.timeZone))", kind: .reopen, date: fire)) }
        }
        return out
    }
}
