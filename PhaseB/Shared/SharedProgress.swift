import Foundation

/// Today's progress, shared between the app and its Screen Time extensions via the App Group.
struct SharedProgress: Codable {
    var day: String
    var pagesRead: Int
    var target: Int
    var emergencyUsed: Int
    var emergencyUntil: Date?

    static let groupID = "group.app.baadwirdak"
    static let emergencyPerDay = 2
    static let emergencyMinutes = 5

    var pagesLeft: Int { max(0, target - pagesRead) }
    var isDone: Bool { target > 0 && pagesRead >= target }
    var emergencyLeft: Int { max(0, Self.emergencyPerDay - emergencyUsed) }

    static func load() -> SharedProgress? {
        guard let data = UserDefaults(suiteName: groupID)?.data(forKey: "progress") else { return nil }
        return try? JSONDecoder().decode(SharedProgress.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.groupID)?.set(data, forKey: "progress")
    }
}
