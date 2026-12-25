#if LOCK      // App/Lock/AppLock.swift
import Foundation

/// Today's reading, shared between the app and its Screen Time extensions through the App Group.
/// The app writes it whenever progress or settings change; the extensions only read it (the
/// monitor resets the day, the shield action spends a short unlock).
struct SharedProgress: Codable, Equatable {
    /// The app's reading day ("2027-02-19"); empty after the monitor starts a new day.
    var day = ""
    var pagesRead = 0
    var target = 0
    /// A paused reading day does not disable tomorrow's daily monitor.
    var pausedDay: String?
    /// The reading lock is enabled and Screen Time access was granted.
    var lockOn = false
    /// Short unlocks allowed per day (2, or 3 with Plus).
    var emergencyPerDay = 2
    var emergencyUsed = 0
    var emergencyUntil: Date?
    /// A prayer pause («وقفة للصلاة») shields the chosen apps until this time, whatever the reading.
    var prayerPauseUntil: Date?
    /// The days of Eid, from one reading-day reset to another: no reading shield inside them, but the daily schedule
    /// keeps running, so the lock returns by itself after Eid. Until the sighting is chosen it spans every day Eid
    /// could fall on.
    var quiet: [DateInterval]?
    /// The plan's reading target for the coming days, by day key ("2027-03-12"), so a phone left closed for days locks
    /// with that day's own target (none once a khatmah is finished), not the last one the app wrote.
    var upcoming: [String: Int]?
    /// When the app last registered the daily schedule: iOS can start an interval the moment it's registered, and that
    /// mustn't begin a new reading day in the middle of one.
    var registeredAt: Date?
    /// The week's prayers the apps lock for by themselves; none with that switch off. Kept under a key of its own,
    /// which only the app writes: an extension saving its part just as a prayer is ticked would put it back.
    var prayers: [LockedPrayer] = []

    static let emergencyMinutes = 5

    var pagesLeft: Int { max(0, target - pagesRead) }
    var isDone: Bool { target > 0 && pagesRead >= target }
    var emergencyLeft: Int { max(0, emergencyPerDay - emergencyUsed) }
    var isPausedToday: Bool { pausedDay != nil && pausedDay == day }
    /// One of the two locks that come by themselves is on: until the reading is done, or at each prayer.
    var isOn: Bool { lockOn || !prayers.isEmpty }

    var inEmergency: Bool { inEmergency(at: Date()) }
    var inPrayerPause: Bool { inPrayerPause(at: Date()) }
    var shouldShield: Bool { shouldShield(at: Date()) }

    func inEmergency(at now: Date) -> Bool { (emergencyUntil ?? .distantPast) > now }
    func inPrayerPause(at now: Date) -> Bool { (prayerPauseUntil ?? .distantPast) > now }
    /// The prayer the apps are locked for. Of two that stand close together, the later: its time has come.
    func prayer(at now: Date) -> LockedPrayer? { prayers.filter { $0.holds(at: now) }.max { $0.start < $1.start } }
    /// Until today's reading is done; not on Eid, nor on a day given to rest.
    func readingHolds(at now: Date) -> Bool {
        lockOn && target > 0 && !isPausedToday && !isDone && !(quiet?.contains { $0.contains(now) } ?? false)
    }
    /// Whether the chosen apps should be shielded at that moment. It hangs on the clock and on what is written here, never
    /// on which of iOS's calls came last, so they can come late, twice or in any order. A short unlock lifts both locks
    /// that come by themselves (without it the only quick way out at a prayer would be to tick one not prayed), but never
    /// a pause begun by hand.
    func shouldShield(at now: Date) -> Bool {
        inPrayerPause(at: now) || !inEmergency(at: now) && (prayer(at: now) != nil || readingHolds(at: now))
    }

    /// A date's key in `upcoming`, on the phone's own Gregorian calendar.
    static func dayKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func load() -> SharedProgress {
        func saved<T: Decodable>(_ key: String) -> T? {
            AppGroup.defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        var p: SharedProgress = saved("progress") ?? SharedProgress()
        p.prayers = saved("prayers") ?? []
        return p
    }

    /// All but the prayers.
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        AppGroup.defaults?.set(data, forKey: "progress")
    }

    /// The app's alone.
    func savePrayers() {
        guard let data = try? JSONEncoder().encode(prayers) else { return }
        AppGroup.defaults?.set(data, forKey: "prayers")
    }
}

// Field by field: a value one version can't read takes its default alone, so the extension of an updated app still
// reads what the old app wrote (synthesized decoding failed the whole blob, and the lock stayed off until the app was
// opened). In an extension, the memberwise init stays.
extension SharedProgress {
    /// Not `prayers` (see there).
    enum CodingKeys: String, CodingKey {
        case day, pagesRead, target, pausedDay, lockOn, emergencyPerDay, emergencyUsed, emergencyUntil
        case prayerPauseUntil, quiet, upcoming, registeredAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback }
        func optional<T: Decodable>(_ key: CodingKeys) -> T? { (try? c.decodeIfPresent(T.self, forKey: key)) ?? nil }
        let d = SharedProgress()
        self.init()
        day = value(.day, d.day)
        pagesRead = value(.pagesRead, d.pagesRead)
        target = value(.target, d.target)
        pausedDay = optional(.pausedDay)
        lockOn = value(.lockOn, d.lockOn)
        emergencyPerDay = value(.emergencyPerDay, d.emergencyPerDay)
        emergencyUsed = value(.emergencyUsed, d.emergencyUsed)
        emergencyUntil = optional(.emergencyUntil)
        prayerPauseUntil = optional(.prayerPauseUntil)
        quiet = optional(.quiet)
        upcoming = optional(.upcoming)
        registeredAt = optional(.registeredAt)
    }
}
#endif
