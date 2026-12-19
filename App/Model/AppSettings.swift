import Foundation
import WirdCore

/// Everything the user can change. Saved as JSON next to the reading state.
struct AppSettings: Codable, Equatable {
    enum ResetRule: String, Codable, CaseIterable { case afterFajr, midnight }
    enum ReaderTheme: String, Codable, CaseIterable { case auto, paper, night }

    var onboardingDone = false
    var displayName = ""
    /// Illustrated avatar in circles (AvatarKind raw value).
    var avatar: String?

    // Prayer
    var location: PrayerLocation?
    var method: PrayerMethod?          // nil = automatic from the country
    var hanafiAsr = false
    var hijriAdjustment = 0
    var prayerReminders = false
    // Optional for saves from before reminder types had separate switches.
    var readingReminders: Bool? = false
    // On for new installs: a reminder two days before the first charge (the paywall shows the switch).
    var trialReminders: Bool? = true
    var readingEnabled: Bool {
        get { readingReminders ?? true }
        set { readingReminders = newValue }
    }
    var trialEnabled: Bool {
        get { trialReminders ?? (trialEndsAt != nil) }
        set { trialReminders = newValue }
    }
    var splitAfterPrayers = true       // «٤ صفحات بعد كل صلاة»
    /// The prayers the person reads after (nil = all five). Pages are split over these.
    var readingPrayers: Set<PrayerSlot>?
    var readingSlots: Set<PrayerSlot> { readingPrayers ?? Set(PrayerSlot.obligatory) }

    // Wird
    /// A Ramadan khatmah chosen before Ramadan: it replaces the warm-up goal on 1 Ramadan.
    var scheduledGoal: WirdGoal?
    var resetRule: ResetRule = .afterFajr
    var readerFontSize: Double = 25
    var readerTheme: ReaderTheme = .auto
    enum ReaderLayout: String, Codable, CaseIterable { case verses, pages }
    /// Verse cards (swipe to mark read) or whole mushaf pages. nil = verses.
    var readerLayoutChoice: ReaderLayout?
    var readerLayout: ReaderLayout { readerLayoutChoice ?? .verses }
    /// The Today screen follows the real time of day (dawn, day, Asr, sunset, night).
    var followSky: Bool?
    var skyFollowsTime: Bool { followSky ?? true }

    // Last ten nights
    var nightReminders: Bool?
    var nightEnabled: Bool {
        get { nightReminders ?? false }
        set { nightReminders = newValue }
    }
    var nightReminderMinute = 2 * 60 + 30  // 2:30 am

    // Prayer pause («وقفة للصلاة»): the length last chosen, and the pause running now.
    var pauseLength: Int?
    var pauseMinutes: Int { pauseLength ?? 20 }
    var activePause: PrayerPause?
    var pauseDeadline: Date?
    var pendingPause: PrayerPause?

    // Lock (Phase B; hidden behind FeatureFlags.lock)
    var lockEnabled = false
    var emergencyUnlocksUsed: [DayKey: Int] = [:]

    // Premium
    var cantAffordGranted = false
    /// When a free trial started here ends; a reminder can go out two days before.
    var trialEndsAt: Date?

    // Onboarding answers (kept on the phone; only coarse buckets go to analytics)
    var onboardingAnswers: OnboardingAnswers?
    /// "family" creates a house, "joined" resumes personal setup then opens the house.
    /// Older saves may still have "join" (enter a code after setup).
    var pendingIntent: String?

    var reminderOptions: ReminderOptions {
        ReminderOptions(location: effectiveLocation, method: effectiveMethod,
                        hanafiAsr: hanafiAsr, prayerReminders: prayerReminders,
                        splitAfterPrayers: splitAfterPrayers, readingSlots: readingSlots,
                        scheduledGoal: scheduledGoal, resetsAtFajr: resetRule == .afterFajr,
                        readingReminders: readingEnabled, nightReminderMinute: nightEnabled ? nightReminderMinute : nil)
    }

    var effectiveMethod: PrayerMethod {
        method ?? effectiveLocation.automaticMethod
    }

    var effectiveLocation: PrayerLocation { location ?? .makkah }
}

struct OnboardingAnswers: Codable, Equatable {
    var forFamily = false
    var hope: String?
    var obstacles: [String] = []
    var phoneHours = 4
}

enum FeatureFlags {
    /// Flip to true the day Apple grants Family Controls (Distribution) for the app and its three
    /// extensions (see LOCK.md). This is the only switch: everything else is built.
    static let lockEntitled = false
    /// The lock's screens show once it's entitled, and in screenshot builds so the design can be
    /// reviewed (there the lock is simulated; no Screen Time calls are made), except "+ship" ones.
    static var lock: Bool { lockEntitled || (ScreenshotMode.screen != nil && !ScreenshotMode.shipping) }
    /// Circles talk to Supabase once `Config.supabaseURL` is filled in; until then they run on-device.
    static var remoteCircles: Bool { !Config.supabaseURL.isEmpty }
}

enum Config {
    static let supabaseURL = "https://tkgtyrobvittcgdgfrce.supabase.co"
    static let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRrZ3R5cm9idml0dGNnZGdmcmNlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1NjYyMjcsImV4cCI6MjExMjE0MjIyN30.gWhfpjrMoy9a645WKmkN14FvZHLdllxquZYY3T8_y9I"   // public anon key (safe to ship; RLS protects data)
    static let privacyURL = URL(string: "https://solry-me.github.io/khatmat-albait/privacy.html")!
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let tanzilURL = URL(string: "https://tanzil.net")!
    static let inviteScheme = "khatmatalbait"
}
