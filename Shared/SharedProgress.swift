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

    static let groupID = "group.app.khatmatalbait"
    static let emergencyMinutes = 5

    var pagesLeft: Int { max(0, target - pagesRead) }
    var isDone: Bool { target > 0 && pagesRead >= target }
    var emergencyLeft: Int { max(0, emergencyPerDay - emergencyUsed) }
    var inEmergency: Bool { (emergencyUntil ?? .distantPast) > Date() }
    var inPrayerPause: Bool { (prayerPauseUntil ?? .distantPast) > Date() }
    /// Whether the chosen apps should be shielded right now: during a prayer pause, or until today's
    /// reading is done (a short unlock lifts only the reading lock, never a prayer pause).
    var isPausedToday: Bool { pausedDay != nil && pausedDay == day }
    var inQuiet: Bool { quiet?.contains { $0.contains(Date()) } ?? false }
    var shouldShield: Bool { inPrayerPause || (lockOn && target > 0 && !isPausedToday && !isDone && !inEmergency && !inQuiet) }

    static var defaults: UserDefaults? { UserDefaults(suiteName: groupID) }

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
