import Foundation

/// The app's small JSON files, in one folder (the app's `Storage`). They live here so that what
/// happens to someone's record when the disk is full, a file is damaged or the phone is still locked
/// is tested on Linux.
public struct SavedFiles {
    public let directory: URL
    /// What this run learned about its files: names that exist but couldn't be read yet (still
    /// locked before the first unlock: never written over, r43 #1), and names read only in part (a
    /// newer or older format: the backup is left alone, r44 #4).
    private let run = Run()
    private final class Run {
        var blocked: Set<String> = []
        var keepBackup: Set<String> = []
        var waiting: [Unsaved] = []
        var held: [String: Data] = [:]
    }

    /// A save the disk refused, and the file it mustn't overtake.
    private struct Unsaved {
        let name: String
        let after: String?
        let data: Data
    }

    public init(directory: URL) { self.directory = directory }

    /// Some file couldn't be read yet: the app waits for the unlock (AppModel.reloadAfterUnlock).
    public var hasBlocked: Bool { !run.blocked.isEmpty }
    /// Read the blocked files again on the next `load`.
    public func retryBlocked() { run.blocked.removeAll() }

    /// The saved value, or nil for "nothing saved". A file this version can't decode is kept aside
    /// (never overwritten) and the last good copy stands in; a file that can't be read yet is left
    /// alone for this run. It used to read every failure as "new user", and the empty state was
    /// saved over the real one before the first frame (r43 #1). A file read only in part (a value
    /// or a key this version doesn't know) is used, but a copy is kept and the backup left alone.
    public func load<T: Codable>(_ type: T.Type, from name: String) -> T? {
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
            } else if (try? Data(contentsOf: backupFile(name))) != data {
                // What was just read whole is the newest good copy there is. The daily copy alone kept
                // the first save of its day: for settings, the first step of a setup done in one sitting.
                try? data.write(to: backupFile(name), options: .atomic)
            }
            return value
        } catch {
            keepAside(data, name)
            return backup(type, name)
        }
    }

    /// Writes atomically, then keeps a copy at most once a day for `load` to fall back on. A save the
    /// disk refuses (it's full) waits for `retryUnsaved`: it was dropped without a word, and the pages
    /// behind it were gone at the next launch.
    /// - Parameter after: a file this one waits for while that one is refused. On 1 Ramadan the settings
    ///   forget the waiting plan once the record has started it: saved alone, they lost the plan.
    public func save<T: Encodable>(_ value: T, as name: String, after: String? = nil) {
        guard !run.blocked.contains(name), let data = try? JSONEncoder().encode(value) else { return }
        run.waiting.removeAll { $0.name == name }
        run.waiting.append(Unsaved(name: name, after: after, data: data))
        retryUnsaved()
    }

    /// Something isn't on the disk yet.
    public var hasUnsaved: Bool { !run.waiting.isEmpty }

    /// Writes what the disk refused earlier. One file it still refuses doesn't hold back the others,
    /// except those that asked to come after it.
    public func retryUnsaved() {
        for next in run.waiting.filter({ $0.after == nil }) + run.waiting.filter({ $0.after != nil }) {
            if let first = next.after, run.waiting.contains(where: { $0.name == first }) { continue }
            if write(next.data, next.name) { run.waiting.removeAll { $0.name == next.name } }
        }
    }

    /// Keeps something small while the other files are still locked (a prayer ticked from its reminder
    /// before the phone's first unlock). Its file has no protection, so it can be written then, and the
    /// tap survives the app being closed before the unlock.
    public func hold<T: Codable>(_ item: T, as name: String) {
        guard let data = try? JSONEncoder().encode(held(T.self, name) + [item]) else { return }
        run.held[name] = data
        try? data.write(to: file(name), options: [.atomic, .noFileProtection])
    }

    /// What was held, once: it's let go here.
    public func takeHeld<T: Codable>(_ type: T.Type, from name: String) -> [T] {
        let items = held(type, name)
        run.held[name] = nil
        try? FileManager.default.removeItem(at: file(name))
        return items
    }

    private func held<T: Codable>(_ type: T.Type, _ name: String) -> [T] {
        guard let data = run.held[name] ?? (try? Data(contentsOf: file(name))) else { return [] }
        return (try? JSONDecoder().decode([T].self, from: data)) ?? []
    }

    private func write(_ data: Data, _ name: String) -> Bool {
        guard (try? data.write(to: file(name), options: .atomic)) != nil else { return false }
        guard !run.keepBackup.contains(name) else { return true }
        let copy = backupFile(name)
        let written = (try? copy.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if written.map({ Date().timeIntervalSince($0) > 86_400 }) ?? true {
            try? data.write(to: copy, options: .atomic)
        }
        return true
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
