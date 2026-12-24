import Foundation

/// How long the app waits between looks at the server: every 30 seconds while the family shows, and gently longer
/// while the server keeps failing (up to five minutes), so a struggling server isn't asked harder by every open
/// phone. Opening the app or changing something still asks at once.
public struct SyncPace: Sendable, Equatable {
    public static let usual: TimeInterval = 30
    public static let longest: TimeInterval = 300
    /// Where this phone's waits fall between half of each and the whole: phones turned away in the same minute (all
    /// reminded at Maghrib, one address between them) must not all come back in the same minute.
    private let share: Double
    private var failures = 0
    private var last: Date?
    public init(share: Double = .random(in: 0...1)) { self.share = min(max(share, 0), 1) }

    /// One look ended. `failing` is the server's fault only: a phone without a connection costs the
    /// server nothing, and should see the family soon after it's back.
    public mutating func looked(failing: Bool, at now: Date) {
        failures = failing ? failures + 1 : 0
        last = now
    }

    public var failing: Bool { failures > 0 }

    public var pause: TimeInterval {
        guard failing else { return Self.usual }
        return min(Self.longest, Self.usual * pow(2, Double(min(failures, 10)))) * (1 + share) / 2
    }

    /// Whether it's time to look again. A clock set back since must not hold it up for hours.
    public func isDue(at now: Date) -> Bool {
        guard let last else { return true }
        let gone = now.timeIntervalSince(last)
        return gone < 0 || gone >= pause
    }
}

/// Something that happened to a person's change or place in a house (their part went to a relative,
/// their membership ended). It's known only to the sync that met it, and the next one, often within
/// the second, used to clear it unread. It stands until the family screen has shown it long enough to be
/// read: a sync on Home meets it too, and its half minute was over before the family tab was opened.
public struct SyncNotice: Sendable, Equatable {
    public static let stands: TimeInterval = 30
    private var text: String?
    private var seenAt: Date?
    public init() {}

    /// Beside what no one has read yet, or in the place of what has been. `again`: said even if the same words wait
    /// already (two houses can have one name).
    public mutating func raise(_ text: String, again: Bool = false) {
        if let waiting = unseen {
            if again || !waiting.contains(text) { self.text = waiting + "\n" + text }
        } else {
            self.text = text; seenAt = nil
        }
    }
    /// The family screen shows these words now: its own, or others (a join that failed), under which it hasn't been read.
    public mutating func seen(_ words: String?, at now: Date) { if let text, text == words, seenAt == nil { seenAt = now } }
    public mutating func clear() { text = nil }
    /// Something new was asked for, which answers what was read; what no one has read yet still waits for them.
    public mutating func answered() { if seenAt != nil { clear() } }

    /// What no one has been shown yet, for the app to keep.
    public var unseen: String? { seenAt == nil ? text : nil }

    /// The notice to show now, or nil. A clock set back must not keep it up for hours.
    public func standing(at now: Date) -> String? {
        guard let seenAt else { return text }
        return abs(now.timeIntervalSince(seenAt)) < Self.stands ? text : nil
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
