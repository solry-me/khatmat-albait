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
    /// The days of Eid, from one reading-day reset to another: no reading shield inside them, but
    /// the daily schedule keeps running, so the lock returns by itself after Eid (r34 #4). Until the
    /// sighting is chosen it spans every day Eid could fall on.
    var quiet: [DateInterval]?
    /// The plan's reading target for the coming days, by day key ("2027-03-12"), so a phone left
    /// closed for days locks with that day's own target (none once a khatmah is finished), not the
    /// last one the app wrote (r42 #3).
    var upcoming: [String: Int]?
    /// When the app last registered the daily schedule: iOS can start an interval the moment it's
    /// registered, and that mustn't begin a new reading day in the middle of one (r42 #6).
    var registeredAt: Date?

    #if TEST_COPY
    /// The copy on the owner's phone, signed by a free team: the real group's name is kept for the App Store.
    static let groupID = "group.app.khatmatalbait.test"
    #else
    static let groupID = "group.app.khatmatalbait"
    #endif
    static let emergencyMinutes = 5

    var pagesLeft: Int { max(0, target - pagesRead) }
    var isDone: Bool { target > 0 && pagesRead >= target }
    var emergencyLeft: Int { max(0, emergencyPerDay - emergencyUsed) }
    var inEmergency: Bool { (emergencyUntil ?? .distantPast) > Date() }
    var inPrayerPause: Bool { (prayerPauseUntil ?? .distantPast) > Date() }
    var isPausedToday: Bool { pausedDay != nil && pausedDay == day }
    var inQuiet: Bool { quiet?.contains { $0.contains(Date()) } ?? false }
    /// Whether the chosen apps should be shielded right now: during a prayer pause, or until today's
    /// reading is done (a short unlock lifts only the reading lock, never a prayer pause).
    var shouldShield: Bool { inPrayerPause || (lockOn && target > 0 && !isPausedToday && !isDone && !inEmergency && !inQuiet) }

    static var defaults: UserDefaults? { UserDefaults(suiteName: groupID) }

    /// A date's key in `upcoming`, on the phone's own Gregorian calendar.
    static func dayKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func load() -> SharedProgress {
        guard let data = defaults?.data(forKey: "progress"),
              let p = try? JSONDecoder().decode(SharedProgress.self, from: data) else { return SharedProgress() }
        return p
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.defaults?.set(data, forKey: "progress")
    }
}

// Field by field: a value one version can't read takes its default alone, so the extension of an
// updated app still reads what the old app wrote (synthesized decoding failed the whole blob, and
// the lock stayed off until the app was opened; r43 #10). In an extension, the memberwise init stays.
extension SharedProgress {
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
