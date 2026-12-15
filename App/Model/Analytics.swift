import Foundation
import os

/// Events from SPEC.md §5. Prints to the console for now; TelemetryDeck (free tier) gets
/// plugged in here once there's an app ID, without touching any screen.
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
    private static let log = Logger(subsystem: "app.khatmatalbait", category: "analytics")
    static var enabled = true

    static func track(_ event: AnalyticsEvent, _ properties: [String: String] = [:]) {
        guard enabled else { return }
        log.info("event \(event.rawValue, privacy: .public) \(properties.description, privacy: .private)")
    }
}
