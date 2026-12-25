#if LOCK      // App/Lock/AppLock.swift
import FamilyControls
import Foundation
import Observation
import WirdCore

/// The lock, from the app's side: Screen Time access, the chosen apps, and keeping the shared
/// progress (and so the shields) in step with today's reading.
///
/// Real Screen Time calls happen only when `live`: the Family Controls entitlement is granted
/// (`FeatureFlags.lockEntitled`) and the app isn't running a screenshot demo. Otherwise the
/// controller plays a believable configured lock so the screens can be designed and reviewed.
@MainActor
@Observable
final class LockController {
    enum Access { case notDetermined, denied, approved }

    let live: Bool
    private(set) var access: Access
    var lastError: String?
    /// The apps, categories and sites the person chose. Saving shares it with the extensions.
    private(set) var selection: FamilyActivitySelection
    /// Mirrors the shared progress for the screens (refreshed on every sync).
    private(set) var progress: SharedProgress
    private var scheduledReset: Int?

    /// Free locks up to this many picks (an app, a category or a site each count one); Plus is unlimited.
    static let freeLimit = 3

    init(demo: Bool) {
        let live = FeatureFlags.lockEntitled && !demo
        self.live = live
        if live {
            access = Self.map(AuthorizationCenter.shared.authorizationStatus)
            selection = LockShield.loadSelection()
            progress = SharedProgress.load()
        } else {
            access = .approved
            selection = FamilyActivitySelection()
            progress = SharedProgress(day: "", pagesRead: 0, target: 0, lockOn: true, emergencyPerDay: 2, emergencyUsed: 0)
        }
    }

    /// How many picks are in the selection (the demo shows a typical free set of three).
    var chosenCount: Int {
        live ? selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count : 3
    }

    /// The same truth used by the status card for reading locks and prayer pauses.
    var shieldsUp: Bool { access == .approved && chosenCount > 0 && progress.shouldShield }

    /// Refresh changes made in Settings or by the shield extensions.
    func refresh() {
        guard live else { return }
        access = Self.map(AuthorizationCenter.shared.authorizationStatus)
        selection = LockShield.loadSelection()
        progress = SharedProgress.load()
    }

    /// A short unlock whose five minutes have passed while the app was open.
    func shortUnlockIsOver(at now: Date) -> Bool { progress.emergencyUntil.map { $0 <= now } ?? false }

    /// Whether a prayer pause can lock anything: Screen Time access and at least one chosen app.
    var canPausePrayer: Bool { access == .approved && chosenCount > 0 }

    /// The length asked for, never shorter than iOS can lock for.
    func pauseLength(_ minutes: Int) -> Int { max(LockShield.shortestPauseMinutes, minutes) }

    /// Whether a pause locked the apps when it began, so its page says how they are.
    func holds(_ pause: PrayerPause) -> Bool { pause.locks }

    func startPrayerPause(minutes: Int) {
        if live {
            LockShield.startPrayerPause(minutes: minutes)
            progress = SharedProgress.load()
        } else {
            progress.prayerPauseUntil = Date().addingTimeInterval(TimeInterval(minutes * 60))
        }
    }

    func endPrayerPause() {
        if live {
            LockShield.endPrayerPause()
            progress = SharedProgress.load()
        } else {
            progress.prayerPauseUntil = nil
        }
    }

    func requestAccess() async {
        guard live else { return }
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            lastError = nil
        } catch {
            lastError = Copy.Lock.accessFailed
        }
        access = Self.map(AuthorizationCenter.shared.authorizationStatus)
    }

    /// Saves a new choice of apps. Over the free limit without Plus, the choice is kept back and
    /// the caller shows the paywall.
    @discardableResult
    func choose(_ new: FamilyActivitySelection, premium: Bool) -> Bool {
        let count = new.applicationTokens.count + new.categoryTokens.count + new.webDomainTokens.count
        guard premium || count <= Self.freeLimit else { return false }
        selection = new
        if live {
            LockShield.saveSelection(new)
            LockShield.sync()
        }
        return true
    }

    /// Writes today's reading for the extensions and puts the shields up or down.
    /// - Parameters:
    ///   - resetLocal: the daily reset as hour and minute on the device's clock.
    func sync(day: DayKey, pagesRead: Int, target: Int, on: Bool, paused: Bool, quiet: [DateInterval],
              upcoming: [DayKey: Int], emergencyPerDay: Int, resetLocal: (hour: Int, minute: Int)) {
        refresh()
        var p = live ? SharedProgress.load() : progress
        if p.day != day.description {
            p.day = day.description
            p.emergencyUsed = 0
            p.emergencyUntil = nil
        }
        p.pausedDay = paused ? day.description : nil
        p.pagesRead = pagesRead
        p.target = target
        p.quiet = quiet.isEmpty ? nil : quiet
        p.upcoming = upcoming.isEmpty ? nil : Dictionary(uniqueKeysWithValues: upcoming.map { ($0.key.description, $0.value) })
        p.lockOn = on && access == .approved
        if !p.lockOn { p.emergencyUntil = nil }
        p.emergencyPerDay = emergencyPerDay
        progress = p
        guard live else { return }
        p.save()
        if let until = p.emergencyUntil, until <= Date() {
            LockShield.endEmergency()
        } else {
            LockShield.sync(p)
        }
        let reset = resetLocal.hour * 60 + resetLocal.minute
        if p.lockOn, scheduledReset != reset {
            LockShield.scheduleDaily(hour: resetLocal.hour, minute: resetLocal.minute)
            scheduledReset = reset
        } else if !p.lockOn {
            LockShield.stopAll()
            scheduledReset = nil
        }
    }

    /// A five-minute unlock from inside the app.
    @discardableResult
    func shortUnlock() -> Bool {
        guard shieldsUp, !progress.inPrayerPause, live else { return false }
        let ok = LockShield.startEmergency()
        progress = SharedProgress.load()
        return ok
    }

    private static func map(_ status: AuthorizationStatus) -> Access {
        switch status {
        case .approved: return .approved
        case .denied: return .denied
        default: return .notDetermined
        }
    }
}
#endif
