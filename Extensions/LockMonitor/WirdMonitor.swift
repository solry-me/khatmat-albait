import DeviceActivity
import Foundation

/// Runs in the background on iOS's schedule:
/// - at the daily reset (after Fajr by default) a new reading day starts: today's pages go back to
///   zero, the short unlocks refill, and the chosen apps lock again;
/// - at each prayer's adhan they lock, and its time up they open, with that switch on;
/// - five minutes into a short unlock (the interval's warning), the apps lock again;
/// - when a prayer pause's time is up, its shields come down.
/// Only the new day needs to know which call it was. Everything else is worked out anew each time (`LockShield.settle`).
final class WirdMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        if activity == LockShield.wirdDay { startDay() }
        LockShield.settle()
    }

    override func intervalWillEndWarning(for activity: DeviceActivityName) {
        super.intervalWillEndWarning(for: activity)
        LockShield.settle()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        LockShield.settle()
    }

    private func startDay() {
        var progress = SharedProgress.load()
        // iOS may call a moment early.
        let now = Date(), began = LockShield.dayBegan(at: now.addingTimeInterval(60)) ?? now
        // This day is written already: the call is late, or a second one, or the app has only asked for the hours anew.
        // Taken for a new day it locked the apps again after the reading was done.
        if let written = progress.writtenAt, written >= began { return }
        progress.writtenAt = max(now, began)
        progress.day = ""                 // the app writes the real day key when it next opens
        progress.pagesRead = 0
        progress.emergencyUsed = 0
        progress.emergencyUntil = nil
        // The plan's own target for today, when the app left one.
        if let target = progress.upcoming?[SharedProgress.dayKey(now)] { progress.target = target }
        progress.save()
    }
}
