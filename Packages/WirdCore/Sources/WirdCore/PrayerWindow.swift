import Foundation

/// The time kept for a prayer: from its adhan, for as long as the person's own pause. The app asks for a week of them at
/// once, because it can stay closed that long.
public struct PrayerWindow: Equatable, Sendable {
    public let slot: PrayerSlot
    /// The day whose prayer it is: Isha after midnight is still the evening's.
    public let day: DayKey
    public let start, end: Date

    /// No window is shorter: the least iOS can be asked to keep time for.
    public static let shortest: TimeInterval = 15 * 60
    public static let daysAhead = 7

    /// The windows running at `now` and those that begin in the days after it, in order. None for a prayer already
    /// ticked, nor on a reading day given to rest. Eid is like any day here: its prayers are prayed.
    ///
    /// A window ends with its prayer's own time (Fajr at sunrise, Maghrib at Isha), or its quarter of an hour would be
    /// said of a prayer whose time has gone. So where two prayers stand close together the second one's window follows
    /// the first's, or lies over its last minutes.
    public static func ahead(_ o: ReminderOptions, minutes: Int, state: WirdState, hijri: HijriCalendar, now: Date,
                             days: Int = daysAhead) -> [PrayerWindow] {
        let rule = ReadingDayRule(location: o.location, method: o.method, hijri: hijri, resetsAtFajr: o.resetsAtFajr)
        func times(_ day: DayKey) -> PrayerTimesDay? {
            PrayerCalculator.times(on: day, at: o.location, method: o.method, hanafiAsr: o.hanafiAsr,
                                   inRamadan: hijri.isRamadan(day))
        }
        let length = max(shortest, TimeInterval(minutes * 60)), last = now.addingTimeInterval(TimeInterval(days * 86_400))
        // From yesterday's: after midnight last night's Isha can still be running.
        var day = DayKey(now, timeZone: o.location.timeZone).previous
        var next = times(day), out: [PrayerWindow] = []
        for _ in -1...days {
            let today = next, prayed = state.existingRecord(for: day)?.prayers ?? []
            next = times(day.next)
            for slot in PrayerSlot.obligatory where !prayed.contains(slot) {
                guard let start = today?.time(slot), start < last else { continue }
                let left = today?.end(of: slot, nextFajr: next?.fajr)?.timeIntervalSince(start) ?? length
                // A fixed Isha interval can put it at or beyond Fajr in a short summer night.
                guard left > 0 else { continue }
                let end = start.addingTimeInterval(max(shortest, min(length, left)))
                guard end > now, state.pausedDays.isEmpty || !state.pausedDays.contains(rule.day(at: start)) else { continue }
                out.append(PrayerWindow(slot: slot, day: day, start: start, end: end))
            }
            day = day.next
        }
        return out
    }
}
