import Foundation

/// Small JSON files in Application Support. (Phase B moves this into an App Group container
/// so the lock-screen extension can read today's progress.)
struct Storage {
    let directory: URL

    static let live: Storage = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("BaadWirdak", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return Storage(directory: dir)
    }()

    /// Used by screenshot/demo mode so it never touches real data.
    static let scratch: Storage = {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("BaadWirdakDemo", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return Storage(directory: dir)
    }()

    func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        let url = directory.appendingPathComponent("\(name).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    func save<T: Encodable>(_ value: T, as name: String) {
        let url = directory.appendingPathComponent("\(name).json")
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
