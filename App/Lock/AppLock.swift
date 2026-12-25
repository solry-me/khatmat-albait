import Foundation
import WirdCore

// The one place where an app with the Screen Time lock and one without it part (LOCK.md). Until Apple grants Family
// Controls the App Store's build doesn't hold the lock at all: App Review allows nothing dormant (2.5.19). So the lock's
// own files are compiled only with the condition LOCK, and everything else asks `AppLock`, which is the lock or `NoLock`.
//
// The project sets the conditions, for every target at once:
// - project.yml: LOCK in Debug, a simulated lock for the design screens and the robot finger; nothing in Release.
// - project.lock.yml: LOCK and LOCK_ENTITLED, the real one. Choosing that project is the only switch.
// The copy for the owner's phone (scripts/ci-phone.sh) asks for LOCK itself, and plays the lock.

#if LOCK
typealias AppLock = LockController

extension FeatureFlags {
    /// Apple has granted Family Controls (Distribution) for the app and its three extensions: said by the project that
    /// carries them, never by hand.
    #if LOCK_ENTITLED
    static let lockEntitled = true
    #else
    static let lockEntitled = false
    #endif
    /// The lock's screens show once it's entitled, in screenshot builds so the design can be reviewed, and in the copy
    /// for the owner's phone, who asked where it was (simulated in both; no Screen Time calls are made), except on
    /// "+ship" ones.
    static var lock: Bool {
        #if TEST_COPY
        return !ScreenshotMode.shipping
        #else
        return lockEntitled || (ScreenshotMode.screen != nil && !ScreenshotMode.shipping)
        #endif
    }
}
#else
typealias AppLock = NoLock

extension FeatureFlags {
    /// Known while compiling, so the lines and words that wait for the lock are left out as well.
    static var lock: Bool { false }
}

/// What the other screens ask of the lock, where there is none.
struct NoLock {
    init(demo: Date?) {}
    var shieldsUp: Bool { false }
    var chosenCount: Int { 0 }
    var heldPrayer: PrayerSlot? { nil }
    func refresh() {}
    func hasTurned(at now: Date) -> Bool { false }
    func pauseLength(_ minutes: Int) -> Int { minutes }
    func startPrayerPause(minutes: Int) {}
    func endPrayerPause() {}
    /// A pause saved by an app with the lock may say that it locks: here it is only a pause.
    func holds(_ pause: PrayerPause) -> Bool { false }
}

extension AppModel {
    var locksUntilRead: Bool { false }
    var locksAtPrayers: Bool { false }
    var locksInPause: Bool { false }
    func syncLock() {}
    func confirmLock() async {}
}
#endif
