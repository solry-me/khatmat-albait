import Foundation

/// Everything the user can change. Saved as JSON next to the reading state.
public struct AppSettings: Codable, Equatable {
    public init() {}

    public enum ResetRule: String, Codable, CaseIterable { case afterFajr, midnight }
    public enum ReaderTheme: String, Codable, CaseIterable { case auto, paper, night }

    public var onboardingDone = false
    public var displayName = ""
    /// Illustrated avatar in circles (AvatarKind raw value).
    public var avatar: String?

    // Prayer
    public var location: PrayerLocation?
    public var method: PrayerMethod?          // nil = automatic from the country
    public var hanafiAsr = false
    public var hijriAdjustment = 0
    /// Hijri year → observed length. Absent in saves from before the moon choice on Home.
    public var ramadanLength: [Int: Int]?
    public var prayerReminders = false
    // Optional for saves from before reminder types had separate switches.
    public var readingReminders: Bool? = false
    // On for new installs: a reminder two days before the first charge (the paywall shows the switch).
    public var trialReminders: Bool? = true
    public var readingEnabled: Bool {
        get { readingReminders ?? true }
        set { readingReminders = newValue }
    }
    public var trialEnabled: Bool {
        get { trialReminders ?? (trialEndsAt != nil) }
        set { trialReminders = newValue }
    }
    public var splitAfterPrayers = true       // «٤ صفحات بعد كل صلاة»
    /// The prayers the person reads after (nil = all five). Pages are split over these.
    public var readingPrayers: Set<PrayerSlot>?
    public var readingSlots: Set<PrayerSlot> { readingPrayers ?? Set(PrayerSlot.obligatory) }

    // Wird
    /// A Ramadan khatmah chosen before Ramadan: it replaces the warm-up goal on 1 Ramadan.
    public var scheduledGoal: WirdGoal?
    public var resetRule: ResetRule = .afterFajr
    public var readerFontSize: Double = 25
    public var readerTheme: ReaderTheme = .auto
    public enum ReaderLayout: String, Codable, CaseIterable { case verses, pages }
    /// Verse cards (swipe to mark read) or whole mushaf pages. nil = verses.
    public var readerLayoutChoice: ReaderLayout?
    public var readerLayout: ReaderLayout { readerLayoutChoice ?? .verses }
    /// The Today screen follows the real time of day (dawn, day, Asr, sunset, night).
    public var followSky: Bool?
    public var skyFollowsTime: Bool { followSky ?? true }

    // Last ten nights
    public var nightReminders: Bool?
    public var nightEnabled: Bool {
        get { nightReminders ?? false }
        set { nightReminders = newValue }
    }
    public var nightReminderMinute = 2 * 60 + 30  // 2:30 am

    // Prayer pause («وقفة للصلاة»): the length last chosen, and the pause running now.
    public var pauseLength: Int?
    public var pauseMinutes: Int { pauseLength ?? 20 }
    public var activePause: PrayerPause?
    public var pauseDeadline: Date?
    public var pendingPause: PrayerPause?

    // Lock (Phase B; hidden behind FeatureFlags.lock)
    public var lockEnabled = false
    public var emergencyUnlocksUsed: [DayKey: Int] = [:]

    // Premium
    public var cantAffordGranted = false
    /// When a free trial started here ends; a reminder can go out two days before.
    public var trialEndsAt: Date?

    // Onboarding answers (kept on the phone; only coarse buckets go to analytics)
    public var onboardingAnswers: OnboardingAnswers?
    /// "family" creates a house, "joined" resumes personal setup then opens the house.
    /// Older saves may still have "join" (enter a code after setup).
    public var pendingIntent: String?
}

public struct OnboardingAnswers: Codable, Equatable {
    public init(forFamily: Bool = false, hope: String? = nil, obstacles: [String] = [], phoneHours: Int = 4) {
        self.forFamily = forFamily
        self.hope = hope
        self.obstacles = obstacles
        self.phoneHours = phoneHours
    }

    public var forFamily: Bool
    public var hope: String?
    public var obstacles: [String]
    public var phoneHours: Int
}
