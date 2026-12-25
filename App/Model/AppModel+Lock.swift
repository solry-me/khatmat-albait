#if LOCK      // App/Lock/AppLock.swift
import Foundation
import WirdCore

/// What the Screen Time lock is told, and what its card says of Eid.
extension AppModel {
    /// Shares today's reading with the lock and puts the shields up or down to match.
    func syncLock() {
        guard FeatureFlags.lock else { return }
        // The daily schedule stays on whenever the lock is: switching it off on a day with nothing
        // to read, or on Eid, left a phone that stayed closed afterwards without its lock (r34 #4).
        // A day with no target shields nothing anyway, and the days of Eid are passed to the
        // extension as quiet intervals.
        lock.sync(day: today, pagesRead: pagesCounted,
                  target: targetToday, on: settings.lockEnabled, paused: isPausedToday,
                  quiet: eidQuiet, upcoming: plannedTargets(days: 7), emergencyPerDay: isPremium ? 3 : 2,
                  resetLocal: resetOnDeviceClock)
    }

    /// Inside the days of Eid now, on the app's clock (the lock card says so).
    var inEidQuiet: Bool { eidQuiet.contains { $0.contains(now) } }

    /// The days of Eid, when the reading lock stays off. Reading still counts.
    private var eidQuiet: [DateInterval] { hijri.eidQuiet(civil: civilToday, reading: today, clock: clock) }

    /// The daily reset (after Fajr, or midnight) as hour and minute on the device's own clock,
    /// which is what Screen Time schedules use.
    private var resetOnDeviceClock: (hour: Int, minute: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let reset = cal.date(bySettingHour: clock.resetMinute / 60, minute: clock.resetMinute % 60,
                             second: 0, of: now)!
        let c = Calendar.current.dateComponents([.hour, .minute], from: reset)
        return (c.hour ?? 4, c.minute ?? 0)
    }
}
#endif
