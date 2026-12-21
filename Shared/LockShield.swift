import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// The shields themselves: which apps were chosen, and putting the shields up or taking them
/// down. Shared by the app, the monitor extension (new day, end of a short unlock) and the
/// shield-action extension (the short-unlock button).
enum LockShield {
    private static let selectionKey = "lockSelection"
    static let wirdDay = DeviceActivityName("wirdDay")
    static let emergency = DeviceActivityName("emergency")
    static let prayerPause = DeviceActivityName("prayerPause")
    /// DeviceActivity intervals can't be shorter than this, so neither can a prayer pause.
    static let shortestPauseMinutes = 15

    static func loadSelection() -> FamilyActivitySelection {
        guard let data = SharedProgress.defaults?.data(forKey: selectionKey),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
            return FamilyActivitySelection()
        }
        return selection
    }

    static func saveSelection(_ selection: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        SharedProgress.defaults?.set(data, forKey: selectionKey)
    }

    /// Puts the shields up or takes them down to match today's progress.
    static func sync(_ progress: SharedProgress = .load()) {
        let store = ManagedSettingsStore()
        guard progress.shouldShield else {
            store.clearAllSettings()
            return
        }
        let selection = loadSelection()
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }

    /// A short unlock: the shields come down now and go back up after `emergencyMinutes`.
    /// DeviceActivity intervals must be at least 15 minutes long, so the interval runs 15 minutes
    /// and its warning (which fires `emergencyMinutes` in) re-locks.
    @discardableResult
    static func startEmergency(now: Date = Date()) -> Bool {
        var progress = SharedProgress.load()
        guard !progress.inPrayerPause, progress.shouldShield, !progress.inEmergency, progress.emergencyLeft > 0 else { return false }
        progress.emergencyUsed += 1
        progress.emergencyUntil = now.addingTimeInterval(TimeInterval(SharedProgress.emergencyMinutes * 60))
        progress.save()
        ManagedSettingsStore().clearAllSettings()

        let calendar = Calendar.current
        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents([.hour, .minute, .second], from: now),
            intervalEnd: calendar.dateComponents([.hour, .minute, .second], from: now.addingTimeInterval(15 * 60)),
            repeats: false,
            warningTime: DateComponents(minute: 15 - SharedProgress.emergencyMinutes))
        let center = DeviceActivityCenter()
        center.stopMonitoring([emergency])
        try? center.startMonitoring(emergency, during: schedule)
        return true
    }

    /// Ends a short unlock (the monitor calls this; so does the app if it notices the time passed).
    static func endEmergency() {
        var progress = SharedProgress.load()
        progress.emergencyUntil = nil
        progress.save()
        sync(progress)
    }

    /// A prayer pause: the chosen apps lock now and open again by themselves after `minutes`
    /// (the monitor ends it, even if the app is closed).
    static func startPrayerPause(minutes: Int, now: Date = Date()) {
        let length = max(shortestPauseMinutes, minutes)
        var progress = SharedProgress.load()
        progress.prayerPauseUntil = now.addingTimeInterval(TimeInterval(length * 60))
        progress.save()
        sync(progress)
        let calendar = Calendar.current
        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents([.hour, .minute, .second], from: now),
            intervalEnd: calendar.dateComponents([.hour, .minute, .second], from: now.addingTimeInterval(TimeInterval(length * 60))),
            repeats: false)
        let center = DeviceActivityCenter()
        center.stopMonitoring([prayerPause])
        try? center.startMonitoring(prayerPause, during: schedule)
    }

    /// Ends a prayer pause (when its time is up, or early from the app).
    static func endPrayerPause() {
        var progress = SharedProgress.load()
        progress.prayerPauseUntil = nil
        progress.save()
        DeviceActivityCenter().stopMonitoring([prayerPause])
        sync(progress)
    }

    /// Re-locks every day at the reset time (after Fajr by default), via the monitor extension.
    static func scheduleDaily(hour: Int, minute: Int) {
        let center = DeviceActivityCenter()
        let start = hour * 60 + minute
        // Already running at this minute (each cold launch asked again): leave it be.
        if center.activities.contains(wirdDay), defaults?.object(forKey: scheduledMinuteKey) as? Int == start { return }
        // Marked first: if iOS starts the interval at once, the monitor sees it's a registration,
        // not a new day (WirdMonitor).
        var progress = SharedProgress.load()
        progress.registeredAt = Date()
        progress.save()
        defaults?.set(start, forKey: scheduledMinuteKey)
        let endMinute = (hour * 60 + minute + 24 * 60 - 1) % (24 * 60)
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: hour, minute: minute),
            intervalEnd: DateComponents(hour: endMinute / 60, minute: endMinute % 60),
            repeats: true)
        center.stopMonitoring([wirdDay])
        try? center.startMonitoring(wirdDay, during: schedule)
    }

    private static let scheduledMinuteKey = "wirdDayMinute"
    private static var defaults: UserDefaults? { SharedProgress.defaults }

    /// Stops the reading lock; an independent prayer pause keeps its shields and monitor.
    static func stopAll() {
        DeviceActivityCenter().stopMonitoring([wirdDay, emergency])
        defaults?.removeObject(forKey: scheduledMinuteKey)
        sync()
    }
}
