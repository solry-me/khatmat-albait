import Foundation

/// A saved pause keeps the prayer day it started on, including across Fajr.
public struct PrayerPause: Codable, Equatable, Sendable {
    public let slot: PrayerSlot?
    public let start: Date
    public let minutes: Int
    public let locks: Bool
    /// Optional for saves from before the prayer day was recorded.
    public let day: DayKey?
    public var end: Date { start.addingTimeInterval(TimeInterval(minutes * 60)) }

    public init(slot: PrayerSlot?, start: Date, minutes: Int, locks: Bool, day: DayKey? = nil) {
        self.slot = slot
        self.start = start
        self.minutes = minutes
        self.locks = locks
        self.day = day
    }

    /// Whether to ask if its prayer was prayed: on its own day and the next, so last night's Isha can still be
    /// confirmed in the morning. Days later (the phone left off, an old backup restored) the question held Home's
    /// one big button, over the reading, and no other pause could begin.
    public func needsConfirmation(in state: WirdState, today: DayKey) -> Bool {
        guard let slot, let day, day >= today.previous else { return false }
        return state.existingRecord(for: day)?.prayers.contains(slot) != true
    }
}

extension WirdState {
    /// A confirmation can only add the original prayer, never untick it.
    public mutating func confirmPrayer(of pause: PrayerPause, fallbackDay: DayKey) -> Bool {
        let day = pause.day ?? fallbackDay
        guard let slot = pause.slot, existingRecord(for: day)?.prayers.contains(slot) != true else { return false }
        togglePrayer(slot, day: day)
        return true
    }
}

/// A prayer ticked from its reminder while the files were still locked: ticked once they can be read.
public struct HeldPrayer: Codable, Equatable, Sendable {
    public let slot: PrayerSlot
    public let day: DayKey

    public init(slot: PrayerSlot, day: DayKey) {
        self.slot = slot
        self.day = day
    }
}

extension WirdState {
    /// «تسجيل الصلاة» on a reminder, perhaps pressed the next morning: only ever ticks. Says whether it did.
    public mutating func logPrayer(_ slot: PrayerSlot, day: DayKey, today: DayKey) -> Bool {
        guard existingRecord(for: day)?.prayers.contains(slot) != true else { return false }
        if existingRecord(for: day) == nil {
            // The app stayed closed that day. Its record says what it already was, so the tick neither
            // mends a run nor ends one: nothing set after a finished khatmah, otherwise a missed day,
            // whatever has been read since (a khatmah finished today would plan it at zero, r34).
            let planned = WirdPlanner.target(for: goal, on: day, pagesReadBefore: goalPagesCovered(before: today))
            days[day] = DayRecord(target: isGoalFreeGap(day) ? 0 : max(1, planned))
        }
        togglePrayer(slot, day: day)
        return true
    }
}

/// The wall deadline is only a recovery estimate. While the process lives, elapsed time
/// includes suspension and is independent of changes to the device clock.
public struct PauseCountdown: Sendable {
    public let deadline: ContinuousClock.Instant

    public init(_ pause: PrayerPause, savedEnd: Date?, wallNow: Date, instant: ContinuousClock.Instant = .now) {
        let duration = max(0, TimeInterval(pause.minutes) * 60)
        let estimate = (savedEnd ?? pause.end).timeIntervalSince(wallNow)
        deadline = instant.advanced(by: .seconds(min(duration, max(0, estimate))))
    }

    public func remaining(at instant: ContinuousClock.Instant = .now) -> TimeInterval {
        let parts = instant.duration(to: deadline).components
        return max(0, Double(parts.seconds) + Double(parts.attoseconds) / 1e18)
    }

    public func recoveryEnd(wallNow: Date, instant: ContinuousClock.Instant = .now) -> Date {
        wallNow.addingTimeInterval(remaining(at: instant))
    }
}
