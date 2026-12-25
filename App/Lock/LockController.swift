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
    /// A demo's clock stands still at the hour it shows.
    private let stopped: Date?
    private var now: Date { stopped ?? Date() }
    private var syncedAt: Date

    /// - Parameter demo: the hour a screenshot demo shows.
    init(demo: Date?) {
        let live = FeatureFlags.lockEntitled && demo == nil
        self.live = live
        stopped = demo
        syncedAt = demo ?? Date()
        if live {
            access = Self.knownAccess()
            selection = LockShield.loadSelection()
            progress = SharedProgress.load()
        } else {
            access = .approved
            selection = FamilyActivitySelection()
            progress = SharedProgress(day: "", pagesRead: 0, target: 0, lockOn: true, emergencyUsed: 0)
        }
    }

    /// How many picks are in the selection (the demo shows a typical set of three).
    var chosenCount: Int {
        live ? selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count : 3
    }

    /// The same truth used by the status card for reading locks, prayers and prayer pauses.
    var shieldsUp: Bool { access == .approved && chosenCount > 0 && progress.shouldShield(at: now) }
    /// The prayer the apps are locked for by themselves, if it is one, and until when.
    var held: LockedPrayer? { shieldsUp && !progress.inPrayerPause(at: now) ? progress.prayer(at: now) : nil }
    var heldPrayer: PrayerSlot? { held.flatMap { PrayerSlot(rawValue: $0.slot) } }
    var inPrayerPause: Bool { progress.inPrayerPause(at: now) }
    var inShortUnlock: Bool { progress.inEmergency(at: now) }
    /// When a short unlock running now is over and the apps lock again; nil when nothing will hold them by then.
    var locksAgain: Date? { inShortUnlock ? progress.emergencyUntil.flatMap { progress.shouldShield(at: $0) ? $0 : nil } : nil }
    /// The next prayer they will lock for.
    var nextPrayer: PrayerSlot? {
        progress.prayers.filter { $0.start > now }.min { $0.start < $1.start }.flatMap { PrayerSlot(rawValue: $0.slot) }
    }

    /// Refresh changes made in Settings or by the shield extensions.
    func refresh() {
        guard live else { return }
        access = Self.knownAccess()
        selection = LockShield.loadSelection()
        progress = SharedProgress.load()
    }

    /// The clock alone has changed what holds since the last sync, with the app open: a short unlock is over, a prayer's time
    /// has come or gone.
    func hasTurned(at now: Date) -> Bool { progress.shouldShield(at: syncedAt) != progress.shouldShield(at: now) }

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
            progress.prayerPauseUntil = now.addingTimeInterval(TimeInterval(minutes * 60))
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
        lastError = nil
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            Self.wasAllowed = true
        } catch {
            // Only an answer takes back what was allowed, not a request that never reached Apple.
            switch error as? FamilyControlsError {
            case .networkError, .unavailable: break
            default: Self.wasAllowed = false
            }
        }
        access = Self.knownAccess()
        if access != .approved { lastError = Copy.Lock.accessFailed }
    }

    /// Asks Apple anew in this run whether what was allowed still is. Nothing shows to whoever has it; whoever took it back
    /// in Settings is asked once.
    func confirmAccess() async {
        guard live, !confirming, access == .approved, AuthorizationCenter.shared.authorizationStatus == .notDetermined else { return }
        confirming = true
        await requestAccess()
        confirming = false
    }
    @ObservationIgnored private var confirming = false

    /// Saves a new choice of apps.
    func choose(_ new: FamilyActivitySelection) {
        selection = new
        if live {
            LockShield.saveSelection(new)
            LockShield.sync()
        }
    }

    /// Writes today's reading for the extensions and puts the shields up or down.
    /// - Parameters:
    ///   - prayers: the week's windows to lock in; none with that switch off.
    ///   - plusEnds: when a Plus that was cancelled stops, after which nothing locks, the app opened or not.
    ///   - resetLocal: the daily reset as hour and minute on the device's clock.
    func sync(day: DayKey, pagesRead: Int, target: Int, on: Bool, prayers: [PrayerWindow], paused: Bool, quiet: [DateInterval],
              upcoming: [DayKey: Int], plusEnds: Date?, resetLocal: (hour: Int, minute: Int)) {
        refresh()
        syncedAt = now
        var p = live ? SharedProgress.load() : progress
        if p.day != day.description {
            // Empty: the monitor has begun this day, and a short unlock may have been taken since. It goes on, and counts.
            if !p.day.isEmpty {
                p.emergencyUsed = 0
                p.emergencyUntil = nil
            }
            p.day = day.description
        }
        p.writtenAt = now
        p.pausedDay = paused ? day.description : nil
        p.pagesRead = pagesRead
        p.target = target
        p.quiet = quiet.isEmpty ? nil : quiet
        p.upcoming = upcoming.isEmpty ? nil : Dictionary(uniqueKeysWithValues: upcoming.map { ($0.key.description, $0.value) })
        p.plusEnds = plusEnds
        p.lockOn = on && access == .approved
        let before = p.prayers
        p.prayers = access == .approved ? prayers.map { LockedPrayer(slot: $0.slot.rawValue, start: $0.start, end: $0.end) } : []
        if !p.isOn || !p.inEmergency(at: now) { p.emergencyUntil = nil }
        progress = p
        guard live else { return }
        p.save()
        if p.prayers != before { p.savePrayers() }
        LockShield.sync(p)
        LockShield.followPrayers(p.prayers)
        // The new day comes for either lock: with the reading's off it still brings the short unlocks back.
        if p.isOn { LockShield.scheduleDaily(hour: resetLocal.hour, minute: resetLocal.minute) } else { LockShield.stopAll() }
    }

    /// A five-minute unlock from inside the app.
    @discardableResult
    func shortUnlock() -> Bool {
        guard shieldsUp else { return false }
        guard live else { return progress.openBriefly(at: now) }
        let ok = LockShield.startEmergency()
        progress = SharedProgress.load()
        return ok
    }

    /// Apple's status is `notDetermined` in every new run until access is asked for again, allowed or not. Until then what
    /// was last known holds: taken at its word, each launch took the lock down, and one iOS makes out of sight left it so.
    private static func knownAccess() -> Access {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .approved: wasAllowed = true; return .approved
        case .denied: wasAllowed = false; return .denied
        default: return wasAllowed ? .approved : .notDetermined
        }
    }

    private static var wasAllowed: Bool {
        get { AppGroup.defaults?.bool(forKey: "lockAllowed") ?? false }
        set { if newValue != wasAllowed { AppGroup.defaults?.set(newValue, forKey: "lockAllowed") } }
    }
}
#endif
