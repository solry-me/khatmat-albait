import Foundation

/// A calendar day ("2027-02-08"). Wird days, streaks and logs are keyed by this.
public struct DayKey: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year; self.month = month; self.day = day
    }

    /// The calendar day of `date` in `timeZone`.
    public init(_ date: Date, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    public init?(string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    private static let utc: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    /// Noon UTC of this day; a stable anchor for day arithmetic.
    var anchor: Date {
        DayKey.utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    public func adding(days: Int) -> DayKey {
        DayKey(DayKey.utc.date(byAdding: .day, value: days, to: anchor)!, timeZone: DayKey.utc.timeZone)
    }

    public var previous: DayKey { adding(days: -1) }
    public var next: DayKey { adding(days: 1) }

    /// Whole days from `other` to `self` (positive if self is later).
    public func days(since other: DayKey) -> Int {
        DayKey.utc.dateComponents([.day], from: other.anchor, to: anchor).day!
    }

    /// The day of the week, 0 for Sunday to 6 for Saturday.
    public var weekday: Int { DayKey.utc.component(.weekday, from: anchor) - 1 }
    static let friday = 5

    /// Start of this day (midnight) in a time zone.
    public func startDate(in timeZone: TimeZone = .current) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public static func < (a: DayKey, b: DayKey) -> Bool { (a.year, a.month, a.day) < (b.year, b.month, b.day) }
}

extension DayKey: Codable, CodingKeyRepresentable {
    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        guard let key = DayKey(string: s) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad day \(s)"))
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }

    public var codingKey: CodingKey { DayCodingKey(stringValue: description) }

    public init?<T: CodingKey>(codingKey: T) { self.init(string: codingKey.stringValue) }

    private struct DayCodingKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
}

/// Decides which "wird day" a moment belongs to. A new wird day starts at `resetMinute`
/// on the local clock (0 = midnight; the app sets it to today's Fajr by default),
/// so reading at 1am still counts for the night before.
public struct WirdClock: Sendable, Equatable {
    /// When the day turns where the sun gives no Fajr (polar summer or winter): 04:00.
    public static let resetMinuteWithoutFajr = 4 * 60

    public var timeZone: TimeZone
    public var resetMinute: Int

    public init(timeZone: TimeZone = .current, resetMinute: Int = 0) {
        self.timeZone = timeZone
        self.resetMinute = max(0, min(resetMinute, 23 * 60 + 59))
    }

    public func day(for date: Date) -> DayKey {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute], from: date)
        let minute = c.hour! * 60 + c.minute!
        let key = DayKey(date, timeZone: timeZone)
        return minute < resetMinute ? key.previous : key
    }

    /// The moment this wird day began.
    public func start(of day: DayKey) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.date(bySettingHour: resetMinute / 60, minute: resetMinute % 60, second: 0,
                        of: day.startDate(in: timeZone))!
    }
}
