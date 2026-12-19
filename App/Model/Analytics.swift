import Foundation
#if DEBUG
import os
#endif

/// Debug-only diagnostics for the events in SPEC.md §5.
enum AnalyticsEvent: String {
    case onboardingDone = "onboarding_done"
    case goalSet = "goal_set"
    case lockEnabled = "lock_enabled"
    case prayerPauseStarted = "prayer_pause_started"
    case paywallShown = "paywall_shown"
    case trialStarted = "trial_started"
    case purchase
    case cantAffordUsed = "cant_afford_used"
    case wirdCompleted = "wird_completed"
    case circleCreated = "circle_created"
    case inviteShared = "invite_shared"
    case circleJoined = "circle_joined"
    case emergencyUnlock = "emergency_unlock"
}

enum Analytics {
    #if DEBUG
    private static let log = Logger(subsystem: "app.khatmatalbait", category: "analytics")
    #endif
    static var enabled = true

    static func track(_ event: AnalyticsEvent, _ properties: [String: String] = [:]) {
        #if DEBUG
        guard enabled else { return }
        log.info("event \(event.rawValue, privacy: .private) \(properties.description, privacy: .private)")
        #endif
    }
}
