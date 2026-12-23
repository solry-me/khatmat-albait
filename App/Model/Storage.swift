import Foundation
import WirdCore

/// Small JSON files in Application Support. How they're read, saved and retried is `SavedFiles` in
/// WirdCore (so it is tested on Linux). The widgets and the lock read the App Group instead.
typealias Storage = SavedFiles

extension SavedFiles {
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
