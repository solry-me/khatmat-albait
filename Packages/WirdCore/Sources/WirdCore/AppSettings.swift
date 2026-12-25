import Foundation

/// Everything the user can change. Saved as JSON next to the reading state.
public struct AppSettings: Codable, Equatable {
    public init() {}

    /// Pinned: these names are the keys in every user's settings.json.
    enum CodingKeys: String, CodingKey {
        case onboardingDone, displayName, avatar, location, method, hanafiAsr, hijriAdjustment, ramadanLength
        case prayerReminders, readingReminders, trialReminders, splitAfterPrayers, readingPrayers, scheduledGoal
        case resetRule, readerFontSize, readerTheme, readerLayoutChoice, followSky, nightReminders, nightReminderMinute
        case pauseLength, activePause, pauseDeadline, pendingPause, lockEnabled, emergencyUnlocksUsed
        case cantAffordGranted, trialEndsAt, onboardingAnswers, pendingIntent
        case prayerShares
        case openedOn
        case prayerLock
    }

    /// Every field on its own: a value this version can't read (an unknown case, a changed type)
    /// takes its default and the rest of the settings stay (Lenient.swift).
    public init(from decoder: Decoder) throws {
        let c = try LenientReader(decoder, keyedBy: CodingKeys.self)
        let d = AppSettings()
        onboardingDone = c.value(.onboardingDone, or: d.onboardingDone)
        displayName = c.value(.displayName, or: d.displayName)
        avatar = c.optional(.avatar)
        location = c.optional(.location)
        method = c.optional(.method)
        hanafiAsr = c.value(.hanafiAsr, or: d.hanafiAsr)
        hijriAdjustment = c.value(.hijriAdjustment, or: d.hijriAdjustment)
        ramadanLength = c.optional(.ramadanLength)
        prayerReminders = c.value(.prayerReminders, or: d.prayerReminders)
        // nil when missing, as before: older saves migrate from nil (readingEnabled, trialEnabled).
        readingReminders = c.optional(.readingReminders)
        trialReminders = c.optional(.trialReminders)
        splitAfterPrayers = c.value(.splitAfterPrayers, or: d.splitAfterPrayers)
        readingPrayers = c.lenientSet(.readingPrayers)
        scheduledGoal = c.optional(.scheduledGoal)
        resetRule = c.value(.resetRule, or: d.resetRule)
        readerFontSize = c.value(.readerFontSize, or: d.readerFontSize)
        readerTheme = c.value(.readerTheme, or: d.readerTheme)
        readerLayoutChoice = c.optional(.readerLayoutChoice)
        followSky = c.optional(.followSky)
        nightReminders = c.optional(.nightReminders)
        nightReminderMinute = c.value(.nightReminderMinute, or: d.nightReminderMinute)
        pauseLength = c.optional(.pauseLength)
        activePause = c.optional(.activePause)
        pauseDeadline = c.optional(.pauseDeadline)
        pendingPause = c.optional(.pendingPause)
        lockEnabled = c.value(.lockEnabled, or: d.lockEnabled)
        emergencyUnlocksUsed = c.value(.emergencyUnlocksUsed, or: d.emergencyUnlocksUsed)
        cantAffordGranted = c.value(.cantAffordGranted, or: d.cantAffordGranted)
        trialEndsAt = c.optional(.trialEndsAt)
        onboardingAnswers = c.optional(.onboardingAnswers)
        pendingIntent = c.optional(.pendingIntent)
        prayerShares = c.optional(.prayerShares)
        openedOn = c.optional(.openedOn)
        prayerLock = c.optional(.prayerLock)
    }

    public enum ResetRule: String, Codable, CaseIterable { case afterFajr, midnight }
    public enum ReaderTheme: String, Codable, CaseIterable, Sendable { case auto, paper, night }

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
    /// The pages set by hand for each prayer, by its name (nil = shared out evenly).
    public var prayerShares: [String: Int]?
    public var shares: [PrayerSlot: Int]? {
        prayerShares.map { saved in
            Dictionary(uniqueKeysWithValues: saved.compactMap { k, v in PrayerSlot(rawValue: k).map { ($0, v) } })
        }
    }

    /// The day's pages over the five prayers as set by hand, in `PrayerSlot.obligatory` order. A prayer with none
    /// leaves the reading; an even split isn't kept as a choice, so it stays even later on. `shown`: the split it was
    /// changed from. In a small day a prayer can round to none without having been set to none (9, 3, 3, 3, 3 makes 2,
    /// 1, 1, 1, 0 of a five-page warm-up); left alone, it keeps its place in the reading, or Ramadan's plan would drop
    /// it.
    public mutating func setPages(_ split: [Int], from shown: [Int]? = nil) {
        let slots = PrayerSlot.obligatory
        guard split.count == slots.count, split.contains(where: { $0 > 0 }) else { return }
        if let shown, shown.count == split.count {
            let rounded = slots.indices.filter { split[$0] == 0 && shown[$0] == 0 && readingSlots.contains(slots[$0]) }
            let pages = split.reduce(0, +)
            // A weight under half a page: it rounds to none here and grows with the day.
            for weight in rounded.isEmpty ? [] : [4, 3, 2, 1] {
                let shares = Dictionary(uniqueKeysWithValues: slots.indices.compactMap { i -> (PrayerSlot, Int)? in
                    split[i] > 0 ? (slots[i], split[i] * 10) : rounded.contains(i) ? (slots[i], weight) : nil
                })
                let on = Set(shares.keys)
                guard WirdPlanner.prayerSplit(pages, over: on, shares: shares) == split else { continue }
                readingPrayers = on.count == slots.count ? nil : on
                prayerShares = Dictionary(uniqueKeysWithValues: shares.map { ($0.key.rawValue, $0.value) })
                return
            }
        }
        let on = Set(zip(slots, split).filter { $1 > 0 }.map(\.0))
        readingPrayers = on.count == slots.count ? nil : on
        prayerShares = split == WirdPlanner.prayerSplit(split.reduce(0, +), over: on) ? nil
            : Dictionary(uniqueKeysWithValues: zip(slots.map(\.rawValue), split).filter { $1 > 0 })
    }

    /// The city the phone found for itself and has since left: the one to look for again.
    public func cityLeftBehind(in zone: TimeZone) -> PrayerLocation? {
        location.flatMap { $0.needsRefresh(in: zone) ? $0 : nil }
    }

    /// The phone's new answer, if there is one and the city is still the one it was asked about.
    public mutating func follow(_ fix: PrayerLocation?, from city: PrayerLocation) {
        if let fix, location == city { location = fix }
    }

    // Wird
    /// A Ramadan khatmah chosen before Ramadan: it replaces the warm-up goal on 1 Ramadan.
    public var scheduledGoal: WirdGoal?
    public var resetRule: ResetRule = .afterFajr
    public var readerFontSize: Double = 25
    public var readerTheme: ReaderTheme = .auto
    public enum ReaderLayout: String, Codable, CaseIterable, Sendable { case verses, pages }
    /// Verse cards (swipe to mark read) or whole mushaf pages. nil = verses.
    public var readerLayoutChoice: ReaderLayout?
    public var readerLayout: ReaderLayout { readerLayoutChoice ?? .verses }
    /// How the mushaf looks. Nothing about the day, the plan or the reminders hangs on it.
    public struct ReaderLook: Equatable, Sendable {
        public var theme: ReaderTheme
        public var fontSize: Double
        public var layout: ReaderLayout
    }
    public var readerLook: ReaderLook {
        get { ReaderLook(theme: readerTheme, fontSize: readerFontSize, layout: readerLayout) }
        set {
            readerTheme = newValue.theme
            readerFontSize = newValue.fontSize
            // Not chosen stays not chosen.
            if newValue.layout != readerLayout { readerLayoutChoice = newValue.layout }
        }
    }
    /// The Today screen follows the real time of day (dawn, day, Asr, sunset, night).
    public var followSky: Bool?
    public var skyFollowsTime: Bool { followSky ?? true }

    /// The day the person last had the app in front of them (`AppModel.noteOpened`), for the reading reminders. Never
    /// from a run iOS starts out of sight. Optional: later than 1.0.
    public var openedOn: DayKey?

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
    /// Lock at each prayer as well (Plus). Optional: later than 1.0.
    public var prayerLock: Bool?
    /// No longer read: short unlocks are counted in the lock's shared progress. Older saves still hold the key.
    public var emergencyUnlocksUsed: [DayKey: Int] = [:]

    // Premium
    public var cantAffordGranted = false
    /// When a free trial started here ends; a reminder can go out two days before.
    public var trialEndsAt: Date?

    /// Answers to a setup quiz that is gone. Nothing reads them; older saves still hold the key.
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
