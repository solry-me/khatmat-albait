import Foundation

/// Small JSON files in Application Support. (Phase B moves this into an App Group container
/// so the lock-screen extension can read today's progress.)
struct Storage {
    let directory: URL
    /// Files that exist but couldn't be read in this run (still locked before the first unlock):
    /// never written over, so the user's data is there on the next launch (r43 #1).
    private let blocked = Blocked()
    private final class Blocked { var names: Set<String> = [] }

    static let live: Storage = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("KhatmatAlBait", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return Storage(directory: dir)
    }()

    /// Used by screenshot/demo mode so it never touches real data.
    static let scratch: Storage = {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("KhatmatAlBaitDemo", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return Storage(directory: dir)
    }()

    /// The saved value, or nil for "nothing saved". A file this version can't decode is kept aside
    /// (never overwritten) and the last good copy stands in; a file that can't be read yet is left
    /// alone for this run. It used to read every failure as "new user", and the empty state was
    /// saved over the real one before the first frame (r43 #1).
    func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        let data: Data
        do { data = try Data(contentsOf: file(name)) }
        catch CocoaError.fileReadNoSuchFile { return backup(type, name) }
        catch {
            blocked.names.insert(name)
            return nil
        }
        do { return try JSONDecoder().decode(T.self, from: data) }
        catch {
            try? data.write(to: directory.appendingPathComponent("\(name).unreadable-\(Int(Date().timeIntervalSince1970)).json"))
            return backup(type, name)
        }
    }

    /// Writes atomically, then keeps a copy at most once a day for `load` to fall back on.
    func save<T: Encodable>(_ value: T, as name: String) {
        guard !blocked.names.contains(name), let data = try? JSONEncoder().encode(value),
              (try? data.write(to: file(name), options: .atomic)) != nil else { return }
        let copy = backupFile(name)
        let written = (try? copy.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if written.map({ Date().timeIntervalSince($0) > 86_400 }) ?? true {
            try? data.write(to: copy, options: .atomic)
        }
    }

    private func file(_ name: String) -> URL { directory.appendingPathComponent("\(name).json") }
    private func backupFile(_ name: String) -> URL { directory.appendingPathComponent("\(name).bak.json") }

    private func backup<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard let data = try? Data(contentsOf: backupFile(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

/// House data follows the device-only Keychain identity, outside the personal backup.
/// Only a missing file means "no data". A locked or corrupt file must stop restoration.
struct CircleFiles {
    private let root: URL
    private let directory: URL
    private let files = FileManager.default
    static let legacyState = ["circles", "circle-outbox", "circle-sharing", "circle-juz-ledger", "circle-report-day"]

    init(storage: Storage) {
        root = storage.directory
        directory = root.appendingPathComponent("Circles", isDirectory: true)
    }

    func prepare() throws {
        var folder = directory
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        let existing = try files.contentsOfDirectory(atPath: root.path)
        for name in Self.legacyState + ["supabase-session", "circle-deleted-account"] {
            let old = root.appendingPathComponent("\(name).json")
            guard existing.contains(old.lastPathComponent) else { continue }
            try files.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: old.path)
            try files.moveItem(at: old, to: url(name))
        }
    }

    private func url(_ name: String) -> URL { directory.appendingPathComponent("\(name).json") }

    func read<T: Decodable>(_ type: T.Type, _ name: String) throws -> T? {
        do { return try JSONDecoder().decode(type, from: Data(contentsOf: url(name))) }
        catch CocoaError.fileReadNoSuchFile { return nil }
    }

    func write<T: Encodable>(_ value: T, _ name: String) throws {
        // Until first unlock, like the Keychain item (AfterFirstUnlockThisDeviceOnly): with
        // `.complete` a sync while the phone is locked could neither read nor write the house
        // state, and the app may also be launched before the phone is first unlocked.
        try JSONEncoder().encode(value).write(to: url(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func remove(_ name: String) throws {
        do { try files.removeItem(at: url(name)) }
        catch CocoaError.fileNoSuchFile, CocoaError.fileReadNoSuchFile { return }
    }

    func quarantineState() throws {
        let existing = try files.contentsOfDirectory(atPath: directory.path)
        // Move the snapshot last so an interrupted cleanup cannot resurrect loose data.
        for name in Self.legacyState + ["state"] where existing.contains(url(name).lastPathComponent) {
            try files.moveItem(at: url(name), to: url("unmatched-\(UUID().uuidString)"))
        }
    }
}
