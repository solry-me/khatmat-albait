import Foundation
import WirdCore

/// Small JSON files in Application Support. (Phase B moves this into an App Group container
/// so the lock-screen extension can read today's progress.)
struct Storage {
    let directory: URL
    /// What this run learned about its files: names that exist but couldn't be read yet (still
    /// locked before the first unlock: never written over, r43 #1), and names read only in part (a
    /// newer or older format: the backup is left alone, r44 #4).
    private let run = Run()
    private final class Run {
        var blocked: Set<String> = []
        var keepBackup: Set<String> = []
    }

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

    /// Some file couldn't be read yet: the app waits for the unlock (AppModel.reloadAfterUnlock).
    var hasBlocked: Bool { !run.blocked.isEmpty }
    /// Read the blocked files again on the next `load`.
    func retryBlocked() { run.blocked.removeAll() }

    /// The saved value, or nil for "nothing saved". A file this version can't decode is kept aside
    /// (never overwritten) and the last good copy stands in; a file that can't be read yet is left
    /// alone for this run. It used to read every failure as "new user", and the empty state was
    /// saved over the real one before the first frame (r43 #1). A file read only in part (a value
    /// or a key this version doesn't know) is used, but a copy is kept and the backup left alone.
    func load<T: Codable>(_ type: T.Type, from name: String) -> T? {
        let data: Data
        do { data = try Data(contentsOf: file(name)) }
        catch CocoaError.fileReadNoSuchFile { return backup(type, name) }
        catch {
            run.blocked.insert(name)
            return nil
        }
        let lossy = LossyDecoding()
        let decoder = JSONDecoder()
        decoder.userInfo[.lossy] = lossy
        do {
            let value = try decoder.decode(T.self, from: data)
            if lossy.happened || dropsKeys(data, value) {
                keepAside(data, name)
                run.keepBackup.insert(name)
            }
            return value
        } catch {
            keepAside(data, name)
            return backup(type, name)
        }
    }

    /// Writes atomically, then keeps a copy at most once a day for `load` to fall back on.
    func save<T: Encodable>(_ value: T, as name: String) {
        guard !run.blocked.contains(name), let data = try? JSONEncoder().encode(value),
              (try? data.write(to: file(name), options: .atomic)) != nil, !run.keepBackup.contains(name) else { return }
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

    /// One copy per name of a file this version couldn't fully read, kept for a later version;
    /// the first one stays (it was written on every launch; r44 #7).
    private func keepAside(_ data: Data, _ name: String) {
        let aside = directory.appendingPathComponent("\(name).unreadable.json")
        guard !FileManager.default.fileExists(atPath: aside.path) else { return }
        try? data.write(to: aside)
    }

    /// The file has keys this version wouldn't write back (a newer format's fields).
    private func dropsKeys<T: Encodable>(_ data: Data, _ value: T) -> Bool {
        guard let original = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let encoded = try? JSONEncoder().encode(value),
              let again = (try? JSONSerialization.jsonObject(with: encoded)) as? [String: Any] else { return false }
        return !Set(original.keys).isSubset(of: Set(again.keys))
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

    /// Deletes what `quarantineState` kept: those files still hold the house, its code and its people.
    func removeSetAside() throws {
        for name in try files.contentsOfDirectory(atPath: directory.path) where name.hasPrefix("unmatched-") {
            try files.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    func quarantineState() throws {
        let existing = try files.contentsOfDirectory(atPath: directory.path)
        // Move the snapshot last so an interrupted cleanup cannot resurrect loose data.
        for name in Self.legacyState + ["state"] where existing.contains(url(name).lastPathComponent) {
            try files.moveItem(at: url(name), to: url("unmatched-\(UUID().uuidString)"))
        }
    }
}
