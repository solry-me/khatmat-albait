import Foundation

// Saves must outlive the version that wrote them (r43 #6). Synthesized Codable fails a whole file
// on one bad key: an unknown enum case, a renamed field, a changed type. Everything the app saves
// decodes through these instead, so one unreadable value falls back alone and the rest of the
// user's streak, record and plan survive. Keys are pinned with explicit CodingKeys on each type.

/// Raised by the lenient decoders when a value that was there couldn't be read: the save was only
/// partly understood (a newer or older format), so Storage keeps a copy of it aside and leaves the
/// backup alone (r44 #4). Pass one in `JSONDecoder.userInfo[.lossy]`.
public final class LossyDecoding: @unchecked Sendable {
    public private(set) var happened = false
    public init() {}
    func raise() { happened = true }
}

extension CodingUserInfoKey {
    public static let lossy = CodingUserInfoKey(rawValue: "khatmatalbait.lossy")!
}

/// A value that may not decode: nil instead of failing its container.
struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        do { value = try T(from: decoder) }
        catch {
            value = nil
            (decoder.userInfo[.lossy] as? LossyDecoding)?.raise()
        }
    }
}

/// Reads a keyed container value by value, falling back alone and saying so (LossyDecoding).
struct LenientReader<K: CodingKey> {
    private let c: KeyedDecodingContainer<K>
    private let lossy: LossyDecoding?

    init(_ decoder: Decoder, keyedBy: K.Type) throws {
        c = try decoder.container(keyedBy: K.self)
        lossy = decoder.userInfo[.lossy] as? LossyDecoding
    }

    /// The value for `key`, or `fallback` when it's missing or can't be read.
    func value<T: Decodable>(_ key: K, or fallback: T) -> T {
        guard c.contains(key) else { return fallback }
        do { return try c.decodeIfPresent(T.self, forKey: key) ?? fallback }
        catch { lossy?.raise(); return fallback }
    }

    /// An optional value: nil when missing (as synthesized Codable does) or unreadable.
    func optional<T: Decodable>(_ key: K) -> T? {
        guard c.contains(key) else { return nil }
        do { return try c.decodeIfPresent(T.self, forKey: key) }
        catch { lossy?.raise(); return nil }
    }

    /// A set, keeping the elements this version can read (a prayer or deed added later is dropped
    /// alone); nil when the key is missing.
    func lenientSet<T: Decodable & Hashable>(_ key: K) -> Set<T>? {
        guard c.contains(key) else { return nil }
        guard let items = (try? c.decodeIfPresent([Lenient<T>].self, forKey: key)) ?? nil else { lossy?.raise(); return nil }
        let kept = items.compactMap(\.value)
        if kept.count != items.count { lossy?.raise() }
        return Set(kept)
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
