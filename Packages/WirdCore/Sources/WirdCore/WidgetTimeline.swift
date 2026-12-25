import Foundation

/// What the app leaves for its widgets (App Group): today's reading, the plan's coming days and
/// what the prayer times need. The widgets work the rest out themselves, so they turn with the
/// prayers and start each new reading day even while the app stays closed.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var day: DayKey
    public var target: Int
    public var pagesRead: Int
    public var paused: Bool
    /// The plan's target for each coming day, as if nothing more were read.
    public var upcoming: [DayKey: Int]
    public var location: PrayerLocation
    public var method: PrayerMethod
    public var hanafiAsr: Bool
    public var resetsAtFajr: Bool
    public var hijriAdjustment: Int
    public var ramadanLength: [Int: Int]
    /// The prayers ticked, and the day whose prayers they are (it turns at Fajr).
    public var prayerDay: DayKey
    public var prayed: Set<PrayerSlot>
    /// The sura the reading carries on from.
    public var place: String
    /// A khatmah waiting for its day (1 Ramadan). It starts from the first page, so from then on the
    /// widget can't go on naming the warm-up's sura while the app stays closed.
    public var waiting: Waiting?
    /// The khatmah is read to its end: the door stays open until another plan sets something to read.
    public var finished: Bool

    public struct Waiting: Codable, Equatable, Sendable {
        public var start: DayKey
        public var place: String
        public init(start: DayKey, place: String) { self.start = start; self.place = place }
    }

    public init(day: DayKey, target: Int, pagesRead: Int, paused: Bool, upcoming: [DayKey: Int],
                location: PrayerLocation, method: PrayerMethod, hanafiAsr: Bool, resetsAtFajr: Bool,
                hijriAdjustment: Int, ramadanLength: [Int: Int], prayerDay: DayKey, prayed: Set<PrayerSlot>, place: String,
                waiting: Waiting? = nil, finished: Bool = false) {
        self.day = day; self.target = target; self.pagesRead = pagesRead; self.paused = paused
        self.upcoming = upcoming; self.location = location; self.method = method; self.hanafiAsr = hanafiAsr
        self.resetsAtFajr = resetsAtFajr; self.hijriAdjustment = hijriAdjustment; self.ramadanLength = ramadanLength
        self.prayerDay = prayerDay; self.prayed = prayed; self.place = place; self.waiting = waiting; self.finished = finished
    }

    enum CodingKeys: String, CodingKey {
        case day, target, pagesRead, paused, upcoming, location, method, hanafiAsr, resetsAtFajr
        case hijriAdjustment, ramadanLength, prayerDay, prayed, place, waiting, finished
    }

    /// Field by field (Lenient.swift): after an update the widget may draw before the app has written
    /// its own snapshot, and must still read the older version's. Without a day and a place there is
    /// nothing to draw.
    public init(from decoder: Decoder) throws {
        let needed = try decoder.container(keyedBy: CodingKeys.self)
        day = try needed.decode(DayKey.self, forKey: .day)
        location = try needed.decode(PrayerLocation.self, forKey: .location)
        let c = try LenientReader(decoder, keyedBy: CodingKeys.self)
        target = c.value(.target, or: 0)
        pagesRead = c.value(.pagesRead, or: 0)
        paused = c.value(.paused, or: false)
        upcoming = c.value(.upcoming, or: [:])
        method = c.value(.method, or: location.automaticMethod)
        hanafiAsr = c.value(.hanafiAsr, or: false)
        resetsAtFajr = c.value(.resetsAtFajr, or: true)
        hijriAdjustment = c.value(.hijriAdjustment, or: 0)
        ramadanLength = c.value(.ramadanLength, or: [:])
        prayerDay = c.value(.prayerDay, or: day)
        prayed = c.lenientSet(.prayed) ?? []
        place = c.value(.place, or: "")
        waiting = c.optional(.waiting)
        finished = c.value(.finished, or: false)
    }

    /// How many days ahead the app plans for them: past the start of a khatmah that waits for Ramadan (it can be
    /// chosen 45 days before) and the whole of its month, for a phone left closed all that time.
    public static let daysAhead = 90

    static let key = "widget"

    public static func load(from defaults: UserDefaults?) -> WidgetSnapshot? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }

    /// Writes it, and says whether anything changed (so the widgets are redrawn only then).
    @discardableResult
    public func save(to defaults: UserDefaults?) -> Bool {
        guard let defaults, Self.load(from: defaults) != self, let data = try? JSONEncoder().encode(self) else { return false }
        defaults.set(data, forKey: Self.key)
        return true
    }
}

/// The widgets at one instant.
public struct WidgetMoment: Equatable, Sendable {
    public struct Prayer: Equatable, Sendable {
        public let slot: PrayerSlot
        public let time: Date
    }

    public let date: Date
    public let target: Int
    public let pagesRead: Int
    public let paused: Bool
    public let place: String
    public let timeZone: TimeZone
    public let sky: SkyMoment
    /// The five prayers of the day shown, and which are ticked.
    public let prayers: [Prayer]
    public let prayed: Set<PrayerSlot>
    public let current: PrayerSlot?
    public let next: Prayer?
    /// The khatmah is read to its end, and no other plan has begun.
    let finished: Bool

    public var hasReading: Bool { target > 0 && !paused }
    public var pagesLeft: Int { hasReading ? max(0, target - pagesRead) : 0 }
    public var isDone: Bool { hasReading && pagesRead >= target }
    /// The house's door, as on Home (`AppModel.doorOpen`): a day off shuts nothing that was read.
    public var doorOpen: Bool { target > 0 && pagesRead >= target || finished }
    public var progress: Double { target > 0 ? min(1, Double(pagesRead) / Double(target)) : 0 }
    /// The windows lit in the painting, as on Home.
    public var litWindows: Int? { DayRecord.litWindows(read: pagesRead, of: target, done: pagesRead >= target) }
}

public enum WidgetTimeline {
    /// Redraws this far ahead; the system asks again after the last one.
    public static let hours = 30

    /// `now`, then every prayer, every turn of the reading day, and each hour between them (the
    /// sky moves with the clock).
    public static func moments(_ s: WidgetSnapshot, from now: Date) -> [WidgetMoment] {
        let end = now.addingTimeInterval(Double(hours) * 3600)
        let tz = s.location.timeZone
        let today = DayKey(now, timeZone: tz)
        var dates: Set<Date> = []
        // From yesterday: its Isha can still be ahead just after midnight in a high summer, and stayed
        // «the next prayer» up to an hour after it had come.
        for offset in -1...2 {
            let day = today.adding(days: offset)
            if !s.resetsAtFajr { dates.insert(day.startDate(in: tz)) }
            guard let t = times(day, s) else {
                // No Fajr that day: the reading day still turns at the app's 04:00.
                dates.insert(day.startDate(in: tz).addingTimeInterval(4 * 3600))
                continue
            }
            dates.formUnion([t.fajr, t.sunrise, t.dhuhr, t.asr, t.maghrib, t.isha])
        }
        let firstHour = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 3600).rounded(.down) * 3600)
        dates.formUnion((1...hours).map { firstHour.addingTimeInterval(Double($0) * 3600) })
        return [moment(s, at: now)] + dates.filter { $0 > now && $0 <= end }.sorted().map { moment(s, at: $0) }
    }

    public static func moment(_ s: WidgetSnapshot, at date: Date) -> WidgetMoment {
        let tz = s.location.timeZone
        let civil = DayKey(date, timeZone: tz)
        let day = ReadingDayRule(location: s.location, method: s.method, hijri: hijri(s), resetsAtFajr: s.resetsAtFajr).day(at: date)
        // An unopened day starts from its own target with nothing read; past the days the app
        // planned, the last known target stands.
        let sameDay = day <= s.day
        let target = sameDay ? s.target : (s.upcoming[day] ?? s.upcoming.max { $0.key < $1.key }?.value ?? s.target)

        let today = times(civil, s)
        let previous = times(civil.previous, s)
        let beforeFajr = today.map { date < $0.fajr } ?? false
        let shown = beforeFajr ? previous : today
        let prayerDay = beforeFajr ? civil.previous : civil
        let next = today?.next(after: date, includingPreviousNight: previous)
            ?? times(civil.next, s).map { (slot: PrayerSlot.fajr, time: $0.fajr) }
        return WidgetMoment(
            date: date, target: target, pagesRead: sameDay ? s.pagesRead : 0,
            paused: sameDay && s.paused, place: s.waiting.flatMap { day >= $0.start ? $0.place : nil } ?? s.place, timeZone: tz,
            sky: today.map { SkyMoment.at(date, times: $0) } ?? .still(.dhuhr),
            prayers: PrayerSlot.obligatory.compactMap { slot in shown?.time(slot).map { .init(slot: slot, time: $0) } },
            prayed: prayerDay == s.prayerDay ? s.prayed : [],
            current: shown?.current(at: date),
            next: next.map { .init(slot: $0.slot, time: $0.time) },
            // On its own day whatever was left of the day's pages: the last ones can be confirmed as read on paper.
            finished: s.finished && (sameDay || target == 0))
    }

    private static func times(_ day: DayKey, _ s: WidgetSnapshot) -> PrayerTimesDay? {
        PrayerCalculator.times(on: day, at: s.location, method: s.method, hanafiAsr: s.hanafiAsr, inRamadan: hijri(s).isRamadan(day))
    }

    private static func hijri(_ s: WidgetSnapshot) -> HijriCalendar {
        HijriCalendar(adjustment: s.hijriAdjustment, timeZone: s.location.timeZone, ramadanLength: s.ramadanLength)
    }
}

public extension WirdState {
    /// The target a coming day will open with if nothing more is read, a khatmah waiting for
    /// 1 Ramadan included (it starts from the first page whatever the warm-up covered).
    func plannedTarget(on day: DayKey, scheduled: WirdGoal? = nil) -> Int {
        if let scheduled, case let .khatmah(_, start, _, _) = scheduled, day >= start {
            return WirdPlanner.target(for: scheduled, on: day, pagesReadBefore: 0)
        }
        return WirdPlanner.target(for: goal, on: day, pagesReadBefore: goalPagesCovered)
    }

    /// The same for each of the `days` after `today`.
    func plannedTargets(after today: DayKey, days: Int, scheduled: WirdGoal? = nil) -> [DayKey: Int] {
        Dictionary(uniqueKeysWithValues: (1...days).map { offset in
            let day = today.adding(days: offset)
            return (day, plannedTarget(on: day, scheduled: scheduled))
        })
    }
}
