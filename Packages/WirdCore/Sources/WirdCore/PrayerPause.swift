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

    public func needsConfirmation(in state: WirdState) -> Bool {
        guard let slot, let day else { return false }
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
