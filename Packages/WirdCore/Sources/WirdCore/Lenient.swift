import Foundation

// Saves must outlive the version that wrote them (r43 #6). Synthesized Codable fails a whole file
// on one bad key: an unknown enum case, a renamed field, a changed type. Everything the app saves
// decodes through these instead, so one unreadable value falls back alone and the rest of the
// user's streak, record and plan survive. Keys are pinned with explicit CodingKeys on each type.

/// A value that may not decode: nil instead of failing its container.
struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

extension KeyedDecodingContainer {
    /// The value for `key`, or `fallback` when it's missing or can't be read.
    func value<T: Decodable>(_ key: Key, or fallback: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? fallback
    }

    /// An optional value: nil when missing (as synthesized Codable does) or unreadable.
    func optional<T: Decodable>(_ key: Key) -> T? {
        (try? decodeIfPresent(T.self, forKey: key)) ?? nil
    }

    /// A set, keeping the elements this version can read (a prayer or deed added later is dropped
    /// alone); nil when the key is missing.
    func lenientSet<T: Decodable & Hashable>(_ key: Key) -> Set<T>? {
        guard let items = (try? decodeIfPresent([Lenient<T>].self, forKey: key)) ?? nil else { return nil }
        return Set(items.compactMap(\.value))
    }
}

extension String {
    /// Trimmed and cut to `limit` Unicode scalars, the way the server counts (`char_length`), never
    /// splitting a letter from its harakat or an emoji. Cutting by visible letters let a vowelled
    /// dedication through that the server refused, and the refusal deleted the new house (r43 #4).
    public func clipped(toScalars limit: Int) -> String {
        var out = ""
        var count = 0
        for character in trimmingCharacters(in: .whitespacesAndNewlines) {
            let size = character.unicodeScalars.count
            guard count + size <= limit else { break }
            out.append(character)
            count += size
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
