import DeviceActivity
import Foundation

/// Runs in the background on iOS's schedule:
/// - at the daily reset (after Fajr by default) a new reading day starts: today's pages go back to
///   zero, the short unlocks refill, and the chosen apps lock again;
/// - five minutes into a short unlock (the interval's warning), the apps lock again;
/// - when a prayer pause's time is up, its shields come down (unless the reading lock holds them).
final class WirdMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard activity == LockShield.wirdDay else { return }
        var progress = SharedProgress.load()
        let now = Date()
        // Started because the app just registered the schedule (a cold launch, Fajr's minute
        // moving): today's reading, unlocks and shields stay as they are.
        if let registered = progress.registeredAt, abs(now.timeIntervalSince(registered)) < 120 {
            LockShield.sync(progress)
            return
        }
        progress.day = ""                 // the app writes the real day key when it next opens
        progress.pagesRead = 0
        progress.emergencyUsed = 0
        progress.emergencyUntil = nil
        // The plan's own target for today, when the app left one (r42 #3).
        if let target = progress.upcoming?[SharedProgress.dayKey(now)] { progress.target = target }
        progress.save()
        LockShield.sync(progress)
    }

    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        if activity == LockShield.emergency { LockShield.endEmergency() }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity == LockShield.emergency { LockShield.endEmergency() }
        if activity == LockShield.prayerPause { LockShield.endPrayerPause() }
    }
}
