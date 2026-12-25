#if LOCK      // App/Lock/AppLock.swift
import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// The shields themselves: which apps were chosen, and putting the shields up or taking them
/// down. Shared by the app, the monitor extension (a new day, a prayer's time, the end of a short unlock) and the
/// shield-action extension (its buttons).
enum LockShield {
    private static let selectionKey = "lockSelection"
    static let wirdDay = DeviceActivityName("wirdDay")
    static let emergency = DeviceActivityName("emergency")
    static let prayerPause = DeviceActivityName("prayerPause")
    /// DeviceActivity intervals can't be shorter than this, so neither can a prayer pause.
    static let shortestPauseMinutes = 15

    static func loadSelection() -> FamilyActivitySelection {
        guard let data = AppGroup.defaults?.data(forKey: selectionKey),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
            return FamilyActivitySelection()
        }
        return selection
    }

    static func saveSelection(_ selection: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        AppGroup.defaults?.set(data, forKey: selectionKey)
    }

    /// Puts the shields up or takes them down to match what holds at `now`.
    static func sync(_ progress: SharedProgress = .load(), at now: Date = Date()) {
        let store = ManagedSettingsStore()
        guard progress.shouldShield(at: now) else {
            store.clearAllSettings()
            return
        }
        let selection = loadSelection()
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }

    /// What the monitor does at every call of iOS's, whichever it was for: the calls come only once the phone is used, in no
    /// promised order, and one also comes when hours still running are stopped or replaced, which ends nothing. So none of
    /// them is taken at its word: the clock and the app's own list say what holds.
    ///
    /// Asked of a few seconds on: iOS has the hours in whole seconds and may call a moment early, and the call at the end
    /// of something would otherwise find it still holding, with no other to come.
    static func settle() {
        let progress = SharedProgress.load(), now = Date().addingTimeInterval(5)
        sync(progress, at: now)
        followPrayers(progress.prayers, at: now)
    }

    /// Asks iOS to wake the monitor at each prayer's next hours: five activities of the twenty an app may have, renewed as
    /// each ends (by the monitor, with the app closed) from the week the app left. What iOS has already isn't asked again:
    /// hours that are running would end and begin at once, and call the monitor, which asks here.
    static func followPrayers(_ prayers: [LockedPrayer], at now: Date = Date()) {
        let center = DeviceActivityCenter(), running = Set(center.activities)
        let next = LockedPrayer.hours(of: prayers, at: now)
        for slot in ["fajr", "dhuhr", "asr", "maghrib", "isha"] {
            let activity = DeviceActivityName("prayer-\(slot)"), key = "hours-\(slot)"
            guard let hours = next[slot] else {
                if running.contains(activity) { center.stopMonitoring([activity]) }
                continue
            }
            if running.contains(activity), AppGroup.defaults?.string(forKey: key) == hours.mark { continue }
            // Marked first: the monitor can be called before this returns. Refused, it is asked again at the next call.
            AppGroup.defaults?.set(hours.mark, forKey: key)
            do {
                try center.startMonitoring(activity, during: DeviceActivitySchedule(
                    intervalStart: hours.start, intervalEnd: hours.end, repeats: true,
                    warningTime: DateComponents(minute: LockedPrayer.Hours.spare)))
            } catch {
                AppGroup.defaults?.removeObject(forKey: key)
            }
        }
    }

    /// A short unlock: the shields come down now and go back up after `emergencyMinutes`.
    /// DeviceActivity intervals must be at least 15 minutes long, so the interval runs 15 minutes
    /// and its warning (which fires `emergencyMinutes` in) re-locks.
    @discardableResult
    static func startEmergency(now: Date = Date()) -> Bool {
        var progress = SharedProgress.load()
        guard progress.openBriefly(at: now) else { return false }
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

    /// Ends a prayer pause from the app, early or once its time is up.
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
        // Already running at this minute: leave it be.
        if center.activities.contains(wirdDay), scheduledMinute == start { return }
        // Marked first: iOS can start the hours at once, and the monitor asks when the day began (`dayBegan`).
        AppGroup.defaults?.set(start, forKey: scheduledMinuteKey)
        let endMinute = (hour * 60 + minute + 24 * 60 - 1) % (24 * 60)
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: hour, minute: minute),
            intervalEnd: DateComponents(hour: endMinute / 60, minute: endMinute % 60),
            repeats: true)
        center.stopMonitoring([wirdDay])
        // Refused, it is asked again at the app's next sync.
        do { try center.startMonitoring(wirdDay, during: schedule) } catch { AppGroup.defaults?.removeObject(forKey: scheduledMinuteKey) }
    }

    private static let scheduledMinuteKey = "wirdDayMinute"
    private static var scheduledMinute: Int? { AppGroup.defaults?.object(forKey: scheduledMinuteKey) as? Int }

    /// When the reading day running at `now` began, by the phone's own clock, as iOS has its hours.
    static func dayBegan(at now: Date) -> Date? {
        scheduledMinute.flatMap {
            Calendar.current.nextDate(after: now, matching: DateComponents(hour: $0 / 60, minute: $0 % 60), matchingPolicy: .nextTime, direction: .backward)
        }
    }

    /// Stops the locks that come by themselves; an independent prayer pause keeps its shields and monitor.
    static func stopAll() {
        DeviceActivityCenter().stopMonitoring([wirdDay, emergency])
        AppGroup.defaults?.removeObject(forKey: scheduledMinuteKey)
        sync()
    }
}
#endif
