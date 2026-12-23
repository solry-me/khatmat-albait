import Foundation

/// How long the family screen waits between looks at the server: every 20 seconds, and gently longer
/// while the server keeps failing (up to five minutes), so a struggling server isn't asked harder by
/// every open phone. Opening the app or changing something still asks at once.
public struct SyncPace: Sendable, Equatable {
    public static let usual: TimeInterval = 20
    public static let longest: TimeInterval = 300
    private var failures = 0
    public init() {}

    /// One look ended. `failing` is the server's fault only: a phone without a connection costs the
    /// server nothing, and should see the family soon after it's back.
    public mutating func looked(failing: Bool) { failures = failing ? failures + 1 : 0 }

    public var pause: TimeInterval { min(Self.longest, Self.usual * pow(2, Double(min(failures, 10)))) }
}

/// Something that happened to a person's change or place in a house (their part went to a relative,
/// their membership ended). It's known only to the sync that met it, and the next one, often within
/// the second, used to clear it unread. It stands long enough to be read instead.
public struct SyncNotice: Sendable, Equatable {
    public static let stands: TimeInterval = 30
    private var text: String?
    private var raisedAt = Date.distantPast
    public init() {}

    public mutating func raise(_ text: String, at now: Date) { self.text = text; raisedAt = now }
    public mutating func clear() { text = nil }

    /// The notice to show now, or nil. A clock set back must not keep it up for hours.
    public func standing(at now: Date) -> String? {
        abs(now.timeIntervalSince(raisedAt)) < Self.stands ? text : nil
    }
}

extension WirdClock {
    /// When this reading day ends, as told to the server: down to the whole hour. The day usually ends
    /// at Fajr, and its exact minute would hint at where someone lives.
    public func sharedEnd(of day: DayKey) -> Date {
        let end = start(of: day.next).timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (end / 3600).rounded(.down) * 3600)
    }
}
