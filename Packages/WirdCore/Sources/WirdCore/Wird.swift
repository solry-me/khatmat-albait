import Foundation

/// What the user is aiming for.
public enum WirdGoal: Codable, Hashable, Sendable {
    public enum Deadline: Codable, Hashable, Sendable {
        case fixed
        /// A finish accepted after the old deadline, at the pace shown on the sheet.
        case extended(pace: Int)
        case ramadan(year: Int, extraDays: Int)
    }

    /// Finish the whole Quran `count` times between two days (inclusive), e.g. once in Ramadan.
    case khatmah(count: Int, start: DayKey, end: DayKey, deadline: Deadline? = .fixed)
    /// A fixed number of pages every day.
    case daily(pages: Int)

    var acceptedPace: Int? {
        guard case let .khatmah(_, _, _, .extended(pace)?) = self else { return nil }
        return pace
    }

    public var isKhatmah: Bool { if case .khatmah = self { return true } else { return false } }
}

/// Pure planning maths. The plan quietly adapts when someone falls behind; it never scolds.
public enum WirdPlanner {
    /// Pages to read on `day`, given how many goal pages were covered before that day.
    ///
    /// Never more than the whole mushaf: a page counts once a day (re-reading it doesn't add), so
    /// a bigger target could never be completed. Two khatmahs chosen on Ramadan's last day ask
    /// for one mushaf that day, and the rest carries on afterwards at the same capped pace.
    public static func target(for goal: WirdGoal, on day: DayKey, pagesReadBefore: Int) -> Int {
        min(Quran.pageCount, uncappedTarget(for: goal, on: day, pagesReadBefore: pagesReadBefore))
    }

    /// The most Ramadan khatmahs (of three offered) a plan over `days` days can hold, given that
    /// a day holds at most one mushaf.
    public static func maxKhatmahs(days: Int) -> Int {
        max(1, min(3, days))
    }

    private static func uncappedTarget(for goal: WirdGoal, on day: DayKey, pagesReadBefore: Int) -> Int {
        switch goal {
        case .daily(let pages):
            return max(1, pages)
        case let .khatmah(count, start, end, _):
            let total = count * Quran.pageCount
            let remaining = max(0, total - pagesReadBefore)
            if remaining == 0 { return 0 }
            // An accepted finish sets its own pace for the remaining pages.
            if day > end {
                return min(remaining, goal.acceptedPace ?? pagesPerDay(khatmahs: count, days: end.days(since: start) + 1))
            }
            let from = max(day, start)
            let daysLeft = max(1, end.days(since: from) + 1)
            // Nearest, not up: 604/30 -> 20 a day (the familiar "4 pages after each prayer").
            // Re-planning every day absorbs the remainder in the last week, and the last day's
            // target is always exactly what's left.
            return max(1, Int((Double(remaining) / Double(daysLeft)).rounded()))
        }
    }

    /// Pages per day for a fresh khatmah goal, e.g. 1 khatmah in 30 days -> 20, in 29 days -> 21.
    /// Shown in onboarding as the plan preview.
    public static func pagesPerDay(khatmahs: Int, days: Int) -> Int {
        max(1, Int((Double(khatmahs * Quran.pageCount) / Double(max(1, days))).rounded()))
    }

    /// When someone has fallen behind a khatmah, the plan has already spread the missed pages over
    /// the days left. This says so kindly, with the numbers, so the bigger target isn't a surprise.
    /// Nil when on pace (a page or so above pace is just rounding).
    public static func catchUp(for goal: WirdGoal, on day: DayKey, pagesReadBefore: Int) -> CatchUp? {
        guard case let .khatmah(count, start, end, _) = goal, day >= start, day <= end else { return nil }
        let pace = goal.acceptedPace ?? pagesPerDay(khatmahs: count, days: end.days(since: start) + 1)
        let today = target(for: goal, on: day, pagesReadBefore: pagesReadBefore)
        guard today >= pace + 2 else { return nil }
        let daysLeft = end.days(since: day) + 1
        // Moving the finish a week later: what the daily load would become.
        let remaining = max(0, count * Quran.pageCount - pagesReadBefore)
        let relaxed = max(1, Int((Double(remaining) / Double(daysLeft + 7)).rounded()))
        return CatchUp(perDay: today, pace: pace, daysLeft: daysLeft, perDayIfExtended: relaxed)
    }

    /// Splits a day's pages across the prayers the person chose to read after, in prayer order.
    /// Returns five numbers aligned with `PrayerSlot.obligatory` (0 for prayers not chosen).
    /// 21 over {fajr, maghrib} -> [11,0,0,10,0]. An empty choice falls back to all five.
    ///
    /// With `shares` (pages the person set for each prayer) the day keeps their proportions: exactly
    /// their numbers while the day's total is the one they were set for, scaled when it changes (a
    /// khatmah's day moves between 20 and 21). Whole pages, by largest remainder.
    /// 14 with shares 10,1,1,1,1 -> [10,1,1,1,1]; 7 -> [5,1,1,0,0].
    public static func prayerSplit(_ pages: Int, over slots: Set<PrayerSlot>, shares: [PrayerSlot: Int]? = nil) -> [Int] {
        let chosen = PrayerSlot.obligatory.filter { slots.contains($0) }
        guard !chosen.isEmpty else { return prayerSplit(pages) }
        let weights = PrayerSlot.obligatory.map { chosen.contains($0) ? max(0, shares?[$0] ?? 0) : 0 }
        let total = weights.reduce(0, +)
        if shares != nil, total > 0, pages > 0 {
            var out = weights.map { $0 * pages / total }
            let order = weights.indices.sorted { a, b in
                let ra = weights[a] * pages % total, rb = weights[b] * pages % total
                return ra == rb ? a < b : ra > rb
            }
            for i in order.prefix(pages - out.reduce(0, +)) { out[i] += 1 }
            return out
        }
        var parts = prayerSplit(pages, parts: chosen.count)[...]
        return PrayerSlot.obligatory.map { chosen.contains($0) ? parts.popFirst() ?? 0 : 0 }
    }

    /// One prayer's pages changed by hand. A daily goal is the sum of its prayers, so its total moves;
    /// a khatmah's day is set by its finish (`keepsTotal`), so the page comes from the prayer with the
    /// most, or goes to the one with the fewest that is still read after. The day never falls to nothing.
    public static func split(_ split: [Int], changing i: Int, by delta: Int, keepsTotal: Bool) -> [Int] {
        guard split.indices.contains(i) else { return split }
        var out = split
        for _ in 0..<abs(delta) {
            let up = delta > 0
            guard up || out[i] > 0 else { break }
            if keepsTotal {
                let others = out.indices.filter { $0 != i }
                let partner = up ? others.filter { out[$0] > 0 }.max { (out[$0], $0) < (out[$1], $1) }
                                 : (others.filter { out[$0] > 0 }.min { (out[$0], $0) < (out[$1], $1) } ?? others.first)
                guard let partner else { break }
                out[partner] += up ? -1 : 1
            } else if up ? out.reduce(0, +) >= Quran.pageCount : out.reduce(0, +) <= 1 {
                break       // a page counts once a day, so a day holds one mushaf at most
            }
            out[i] += up ? 1 : -1
        }
        return out
    }

    /// Splits a day's pages across the five prayers as evenly as possible, larger parts first.
    /// 20 -> [4,4,4,4,4]; 13 -> [3,3,3,2,2].
    public static func prayerSplit(_ pages: Int, parts: Int = 5) -> [Int] {
        guard parts > 0, pages > 0 else { return Array(repeating: 0, count: max(parts, 0)) }
        let base = pages / parts, extra = pages % parts
        return (0..<parts).map { $0 < extra ? base + 1 : base }
    }
}

public struct CatchUp: Equatable, Sendable {
    /// Today's target, with the missed pages already spread over the days left.
    public let perDay: Int
    /// The even pace the goal started with.
    public let pace: Int
    public let daysLeft: Int
    /// The daily target if the finish moves 7 days later.
    public let perDayIfExtended: Int
}

public enum PrayerSlot: String, Codable, CaseIterable, Sendable, Hashable {
    case fajr, dhuhr, asr, maghrib, isha, taraweeh, qiyam
    public static let obligatory: [PrayerSlot] = [.fajr, .dhuhr, .asr, .maghrib, .isha]
}

/// Simple checklist for each of the last ten nights.
public enum NightDeed: String, Codable, CaseIterable, Sendable, Hashable {
    case qiyam, quran, dua, sadaqah
}

public struct DayRecord: Codable, Equatable, Sendable {
    /// Pages to read this day, fixed the first time the day is opened.
    public var target: Int
    /// Pages marked read this day, in the order they were read (no duplicates).
    public var pages: [Int] = []
    /// New coverage earned today, excluding re-reads. Older records lack this distinction.
    fileprivate var newlyCoveredPages: Int?
    public var completedAt: Date?
    public var prayers: Set<PrayerSlot> = []
    public var night: Set<NightDeed> = []

    public init(target: Int) { self.target = target }

    enum CodingKeys: String, CodingKey { case target, pages, newlyCoveredPages, completedAt, prayers, night }

    /// Field by field (Lenient.swift): a prayer or deed this version doesn't know drops alone.
    public init(from decoder: Decoder) throws {
        let c = try LenientReader(decoder, keyedBy: CodingKeys.self)
        target = c.value(.target, or: 0)
        pages = c.value(.pages, or: [])
        newlyCoveredPages = c.optional(.newlyCoveredPages)
        completedAt = c.optional(.completedAt)
        prayers = c.lenientSet(.prayers) ?? []
        night = c.lenientSet(.night) ?? []
    }

    /// The wird for this day was finished (a day with a target of 0 is neither complete nor missed).
    public var isComplete: Bool { target > 0 && (completedAt != nil || pages.count >= target) }
    public var progress: Double { target == 0 ? 1 : min(1, Double(pages.count) / Double(target)) }
    public var litVents: Int? { Self.litVents(read: pages.count, of: target, done: isComplete) }

    /// How many of the painted house's five vent clusters are lit at night, on Home and in the widgets: the
    /// day's reading in fifths, all five once it's done. None on a day with nothing set (nil: the house stays
    /// as painted).
    static func litVents(read: Int, of target: Int, done: Bool) -> Int? {
        guard target > 0 else { return nil }
        return done ? 5 : min(5, read * 5 / target)
    }
}

public enum MarkResult: Equatable, Sendable {
    case alreadyCounted
    case counted
    /// Today's wird just reached its target.
    case completedWird
    /// The last gap in the mushaf was filled (a khatmah). May also complete the wird.
    case completedKhatmah(wirdAlsoCompleted: Bool)
}

/// Everything about a person's reading, saved as JSON on the device.
public struct WirdState: Codable, Equatable, Sendable {
    public var goal: WirdGoal
    /// Where «أكمل القراءة» opens.
    public var nextPage: Int = 1
    public var khatmahsCompleted: Int = 0
    /// Reading volume since the current goal was set, including re-reads on later days.
    public var goalPagesRead: Int = 0
    public var days: [DayKey: DayRecord] = [:]
    /// «أيام إيقاف مؤقت»: these days neither break nor add to the streak.
    public var pausedDays: Set<DayKey> = []
    /// Six fasts of Shawwal, per Hijri year: indices 0..<6 that are done.
    public var shawwalFasts: [Int: Set<Int>] = [:]
    /// Pages read since the last khatmah. Optional so state saved before it existed still loads
    /// (it then starts empty).
    private var khatmahPagesStore: Set<Int>?
    public var khatmahPages: Set<Int> { khatmahPagesStore ?? [] }

    /// Older saves have only a lifetime count, which cannot identify rounds in this goal.
    private var goalRoundsStore: Int? = 0
    /// The day the dated khatmah plan was finished (optional: older saves lack it).
    private var goalFinishedOnStore: DayKey?
    public var goalRoundsCompleted: Int { goalRoundsStore ?? 0 }
    public var goalPagesCovered: Int { goalRoundsCompleted * Quran.pageCount + khatmahPages.count }

    /// A page still to read that the bookmark left for somewhere else, and the day it did (optional: later than 1.0).
    struct LeftPlace: Codable, Equatable, Sendable {
        let page: Int
        let day: DayKey
    }
    private var leftPlaceStore: LeftPlace?

    /// Pinned: these names, the private ones too, are the keys in every user's wird.json (r43 #6).
    enum CodingKeys: String, CodingKey {
        case goal, nextPage, khatmahsCompleted, goalPagesRead, days, pausedDays, shawwalFasts
        case khatmahPagesStore, goalRoundsStore, goalFinishedOnStore, leftPlaceStore
    }

    /// Field by field, and the days one by one (Lenient.swift): one day this version can't read is
    /// dropped alone, never the other 364; a plan it can't read becomes the five-page wird.
    public init(from decoder: Decoder) throws {
        let c = try LenientReader(decoder, keyedBy: CodingKeys.self)
        goal = c.value(.goal, or: .daily(pages: 5))
        nextPage = min(max(c.value(.nextPage, or: 1), 1), Quran.pageCount)
        khatmahsCompleted = c.value(.khatmahsCompleted, or: 0)
        goalPagesRead = c.value(.goalPagesRead, or: 0)
        let rawDays: [String: Lenient<DayRecord>] = c.value(.days, or: [:])
        var days: [DayKey: DayRecord] = [:]
        for (key, record) in rawDays {
            if let day = DayKey(string: key), let record = record.value { days[day] = record }
        }
        self.days = days
        let paused: [Lenient<DayKey>] = c.value(.pausedDays, or: [])
        pausedDays = Set(paused.compactMap(\.value))
        shawwalFasts = c.value(.shawwalFasts, or: [:])
        khatmahPagesStore = c.optional(.khatmahPagesStore)
        goalRoundsStore = c.optional(.goalRoundsStore)
        goalFinishedOnStore = c.optional(.goalFinishedOnStore)
        leftPlaceStore = c.optional(.leftPlaceStore)
    }

    /// Where the khatmah was before the reading went elsewhere, to be offered as a way back: al-Kahf read on a Friday,
    /// or al-Mulk at night, took the bookmark along, and the place in the khatmah was gone. The bookmark still follows
    /// the reading (someone going on from a paper mushaf means it to), so nothing moves by itself. Offered that day and
    /// the two after, until the page is read.
    public func leftPlace(on today: DayKey) -> Int? {
        guard let left = leftPlaceStore, (1...Quran.pageCount).contains(left.page),
              left.page != nextPage, !khatmahPages.contains(left.page),
              (0...2).contains(today.days(since: left.day)) else { return nil }
        return left.page
    }

    public mutating func returnToLeftPlace(on today: DayKey) {
        guard let page = leftPlace(on: today) else { return }
        nextPage = page
        leftPlaceStore = nil
    }

    /// The bookmark goes on past the page read, and an unread page it leaves for somewhere else is kept.
    private mutating func moveBookmark(past page: Int, on day: DayKey) {
        let next = page == Quran.pageCount ? 1 : page + 1
        guard next != nextPage else { return }
        // The first place left is the khatmah's: after al-Kahf, al-Mulk is one more visit. Before anything is read
        // there is no place to lose.
        if page != nextPage, !khatmahPages.isEmpty, !khatmahPages.contains(nextPage), leftPlace(on: day) == nil {
            leftPlaceStore = LeftPlace(page: nextPage, day: day)
        }
        nextPage = next
    }

    /// Only offer gap recovery once the reader has reached the end of the mushaf.
    public var firstKhatmahGap: Int? {
        guard khatmahPages.contains(Quran.pageCount) else { return nil }
        return (1...Quran.pageCount).first { !khatmahPages.contains($0) }
    }

    /// Replanning keeps today's new pages in today's allocation. A re-read counts toward the
    /// daily wird, but mustn't undo coverage from a previous day.
    public func goalPagesCovered(before day: DayKey) -> Int {
        guard let record = days[day] else { return goalPagesCovered }
        let added = record.newlyCoveredPages ?? khatmahPages.intersection(record.pages).count
        return max(0, goalPagesCovered - added)
    }

    public init(goal: WirdGoal) { self.goal = goal }

    // MARK: Days

    /// Read on this day, and for the khatmah that is open. The pages that closed the last one can be the first of
    /// the next (someone who had begun at page 4 reads 1 to 3 at the end): shown as read, they were passed over,
    /// and were a gap in the new one.
    public func isRead(_ page: Int, on day: DayKey) -> Bool {
        days[day]?.pages.contains(page) == true && khatmahPages.contains(page)
    }

    /// The record for a day, created with its target if it doesn't exist yet.
    public mutating func record(for day: DayKey) -> DayRecord {
        if var r = days[day] {
            // Saved before targets were capped at one mushaf a day: bring it within reach.
            if r.target > Quran.pageCount { r.target = Quran.pageCount; days[day] = r }
            return r
        }
        let r = DayRecord(target: WirdPlanner.target(for: goal, on: day, pagesReadBefore: goalPagesCovered))
        days[day] = r
        return r
    }

    /// Setup is done, and the record starts today. Setup opened once and finished a week later left that first day in
    /// the record, and it and every day since counted as missed. Only while nothing has been read, prayed or kept.
    public mutating func startRecord(on today: DayKey) {
        guard days.values.allSatisfy({ $0.pages.isEmpty && $0.prayers.isEmpty && $0.night.isEmpty }) else { return }
        days = days.filter { $0.key >= today }
    }

    /// Read-only peek; nil if the day was never opened.
    public func existingRecord(for day: DayKey) -> DayRecord? { days[day] }

    public mutating func setGoal(_ goal: WirdGoal, today: DayKey) {
        // Days the app wasn't opened after the old plan was finished had no goal: keep them so
        // before the plan changes, or the streak they bridged breaks at the first tap of
        // «٥ صفحات يوميًا» (r34).
        if let finished = finishedGoalDay {
            var d = finished.next
            while d < today {
                if days[d] == nil { days[d] = DayRecord(target: 0) }
                d = d.next
            }
        }
        goalFinishedOnStore = nil
        self.goal = goal
        // A new goal keeps the unfinished round, but none of the previous goal's full rounds.
        goalRoundsStore = 0
        var today_ = days[today] ?? DayRecord(target: 0)
        let added = min(today_.newlyCoveredPages ?? today_.pages.count, khatmahPages.intersection(today_.pages).count)
        today_.newlyCoveredPages = added
        today_.target = WirdPlanner.target(for: goal, on: today, pagesReadBefore: goalPagesCovered - added)
        goalPagesRead = today_.pages.count
        if today_.target <= 0 || today_.pages.count < today_.target { today_.completedAt = nil }
        days[today] = today_
    }

    /// Moves a khatmah's finish day, keeping every page already read. Today's target is re-planned
    /// (pages already read today still count).
    public mutating func moveFinish(to newEnd: DayKey, today: DayKey) {
        guard case let .khatmah(count, start, end, _) = goal else { return }
        let moved = WirdGoal.khatmah(count: count, start: start, end: newEnd)
        if today > end, newEnd >= today {
            // The offer includes today's reading in today's target, even if accepted mid-day.
            let pace = WirdPlanner.target(for: moved, on: today, pagesReadBefore: goalPagesCovered(before: today))
            replan(.khatmah(count: count, start: start, end: newEnd, deadline: .extended(pace: pace)), today: today)
        } else {
            replan(moved, today: today)
        }
    }

    public mutating func extendFinish(days: Int, today: DayKey) {
        guard case let .khatmah(count, start, end, deadline) = goal else { return }
        var moved = deadline
        if case let .ramadan(year, extra)? = deadline {
            moved = .ramadan(year: year, extraDays: extra + days)
        }
        replan(.khatmah(count: count, start: start, end: end.adding(days: days), deadline: moved), today: today)
    }

    /// An active plan keeps its real start and all pages, even if Ramadan now starts later.
    public mutating func adjustRamadan(from old: HijriCalendar, to new: HijriCalendar, today: DayKey) {
        let adjusted = goal.adjustedRamadan(from: old, to: new, pending: false)
        if adjusted != goal { replan(adjusted, today: today) }
    }

    private mutating func replan(_ updated: WirdGoal, today: DayKey) {
        goal = updated
        var r = days[today] ?? DayRecord(target: 0)
        r.target = WirdPlanner.target(for: goal, on: today, pagesReadBefore: goalPagesCovered(before: today))
        r.completedAt = r.target > 0 && r.pages.count >= r.target ? (r.completedAt ?? Date()) : nil
        days[today] = r
    }

    /// Marks a page as read today. Re-reading the same page on the same day doesn't count twice.
    ///
    /// `coversNewRound`: the page was deliberately read again (every verse swiped anew), so a page
    /// counted earlier today still covers a round that has closed since. A repeated tap or page
    /// turn leaves it alone.
    ///
    /// `keepsBookmark`: read for the house, so one's own place stays where it was.
    @discardableResult
    public mutating func markRead(page: Int, day: DayKey, at date: Date = Date(), coversNewRound: Bool = false,
                                  keepsBookmark: Bool = false) -> MarkResult {
        precondition((1...Quran.pageCount).contains(page))
        var r = record(for: day)
        guard !r.pages.contains(page) else {
            // Counted today already, but a round may have closed since (its last gap, or paper):
            // reading it again covers it for the new round without adding to today's wird.
            // Otherwise its verses stayed marked while the round never got the page (r28 #2).
            var read = khatmahPages
            guard coversNewRound, read.insert(page).inserted else { return .alreadyCounted }
            r.newlyCoveredPages = (r.newlyCoveredPages ?? khatmahPages.intersection(r.pages).count) + 1
            days[day] = r
            if !keepsBookmark { moveBookmark(past: page, on: day) }
            if read.count == Quran.pageCount { return finishKhatmah(on: day, wirdAlsoCompleted: false) }
            khatmahPagesStore = read
            return .counted
        }
        let wasComplete = r.isComplete
        let added = r.newlyCoveredPages ?? khatmahPages.intersection(r.pages).count
        r.pages.append(page)
        goalPagesRead += 1
        if !keepsBookmark { moveBookmark(past: page, on: day) }

        var read = khatmahPages
        let isNew = read.insert(page).inserted
        r.newlyCoveredPages = added + (isNew ? 1 : 0)
        let wirdDone = !wasComplete && r.isComplete
        if wirdDone { r.completedAt = date }
        days[day] = r

        if read.count == Quran.pageCount {
            return finishKhatmah(on: day, wirdAlsoCompleted: wirdDone)
        }
        khatmahPagesStore = read
        return wirdDone ? .completedWird : .counted
    }

    /// What counting one page changed, so that alone can be taken back later, whatever else was logged since.
    public struct PageReceipt: Equatable, Sendable {
        public let page: Int
        public let day: DayKey
        /// It joined that day's pages; it was new to the khatmah.
        let counted: Bool, covered: Bool
        let bookmark: (before: Int, after: Int)
        let left: (before: LeftPlace?, after: LeftPlace?)
        let khatmahs: Int
        public static func == (a: Self, b: Self) -> Bool {
            a.page == b.page && a.day == b.day && a.counted == b.counted && a.covered == b.covered
                && a.bookmark == b.bookmark && a.left == b.left && a.khatmahs == b.khatmahs
        }
    }

    /// The receipt for `page`, marked on `day` between `before` and now. Nil when it changed nothing.
    public func receipt(for page: Int, on day: DayKey, since before: WirdState) -> PageReceipt? {
        let counted = days[day]?.pages.contains(page) == true && before.days[day]?.pages.contains(page) != true
        let covered = khatmahPages.contains(page) && !before.khatmahPages.contains(page)
        guard counted || covered || nextPage != before.nextPage else { return nil }
        return PageReceipt(page: page, day: day, counted: counted, covered: covered,
                           bookmark: (before.nextPage, nextPage), left: (before.leftPlaceStore, leftPlaceStore),
                           khatmahs: khatmahsCompleted)
    }

    /// Takes one counted page back: off its own day, out of the khatmah if it was new there, and the bookmark
    /// back where it stood unless it has moved on. Prayers, other pages and later days stay. (It put back a
    /// whole saved copy, and so did nothing once a prayer had been ticked or Fajr had passed; the verse could
    /// then be swiped again and the page counted on both days: review, 24 Dec 2026.)
    public mutating func takeBack(_ receipt: PageReceipt) {
        let uncovered = receipt.covered && receipt.khatmahs == khatmahsCompleted && khatmahPages.contains(receipt.page)
        if uncovered { khatmahPagesStore = khatmahPages.subtracting([receipt.page]) }
        if var r = days[receipt.day] {
            if receipt.counted, let i = r.pages.firstIndex(of: receipt.page) {
                r.pages.remove(at: i)
                goalPagesRead = max(0, goalPagesRead - 1)
                // It was this page that finished the day.
                if r.pages.count < r.target, r.pages.count + 1 >= r.target { r.completedAt = nil }
            }
            if uncovered, let new = r.newlyCoveredPages { r.newlyCoveredPages = max(0, new - 1) }
            days[receipt.day] = r
        }
        if nextPage == receipt.bookmark.after { nextPage = receipt.bookmark.before }
        if leftPlaceStore == receipt.left.after { leftPlaceStore = receipt.left.before }
    }

    /// The verses marked read, as far as this record bears them out. They are two files, and the record can be the
    /// older one: the app closed between the two saves, or the record was damaged and its copy from the morning
    /// stood in. A page with every verse marked had nothing left to swipe, so it could never count again, and at
    /// the mushaf's end it was a gap with nothing in it to read. It comes back unread.
    public func borneOut(_ marks: Set<VerseRef>, quran: Quran = .shared) -> Set<VerseRef> {
        var marks = marks
        for page in 1...Quran.pageCount where !khatmahPages.contains(page) {
            let verses = quran.verses(onPage: page)
            if verses.allSatisfy(marks.contains) { marks.subtract(verses) }
        }
        return marks
    }

    /// The Ramadan khatmah starts from Al-Fatiha on its first day: the warm-up's pages were
    /// preparation, not the first part of it (onboarding: «تبدأ الختمة تلقائيًا»). Lifetime
    /// khatmahs and the day records stay.
    public mutating func startFreshRound() {
        khatmahPagesStore = []
        goalRoundsStore = 0
        goalFinishedOnStore = nil
        nextPage = 1
        leftPlaceStore = nil
    }

    /// The dated khatmah `plan` is the one being read, even if its finish has moved since. Settings that
    /// couldn't be saved on 1 Ramadan (a full disk) still held it as waiting at the next launch, and
    /// starting it again wiped the pages read in it.
    public func hasStarted(_ plan: WirdGoal) -> Bool {
        guard case let .khatmah(count, start, _, _) = goal, case let .khatmah(planned, first, _, _) = plan else { return false }
        return count == planned && start == first
    }

    /// Explicit confirmation covers every remaining page in this round only. It cannot
    /// add to the daily wird or count a second time.
    public mutating func confirmPaperReading(on day: DayKey? = nil) -> MarkResult {
        guard firstKhatmahGap != nil else { return .alreadyCounted }
        return finishKhatmah(on: day, wirdAlsoCompleted: false)
    }

    private mutating func finishKhatmah(on day: DayKey?, wirdAlsoCompleted: Bool) -> MarkResult {
        khatmahsCompleted += 1
        goalRoundsStore = goalRoundsCompleted + 1
        khatmahPagesStore = []
        // The next round begins at al-Fatiha. Closed by a stretch skipped earlier, by paper or by a part read
        // for the house, it opened wherever that was, with everything before it unread.
        nextPage = 1
        leftPlaceStore = nil
        if goalFinishedOnStore == nil, case let .khatmah(count, _, _, _) = goal, goalRoundsCompleted >= count {
            goalFinishedOnStore = day
        }
        return .completedKhatmah(wirdAlsoCompleted: wirdAlsoCompleted)
    }

    public mutating func togglePrayer(_ slot: PrayerSlot, day: DayKey) {
        var r = record(for: day)
        if r.prayers.contains(slot) { r.prayers.remove(slot) } else { r.prayers.insert(slot) }
        days[day] = r
    }

    public mutating func toggleNightDeed(_ deed: NightDeed, day: DayKey) {
        var r = record(for: day)
        if r.night.contains(deed) { r.night.remove(deed) } else { r.night.insert(deed) }
        days[day] = r
    }

    public mutating func toggleShawwalFast(_ index: Int, hijriYear: Int) {
        var set = shawwalFasts[hijriYear] ?? []
        if set.contains(index) { set.remove(index) } else { set.insert(index) }
        shawwalFasts[hijriYear] = set
    }

    // MARK: Streak

    /// A day the app wasn't opened after the khatmah plan was finished: there was no goal to miss,
    /// so it bridges the streak like a day with no target. Skipping a day of Eid wiped the streak,
    /// while opening the app kept it (r33). Under a live goal a missing day still breaks it.
    func isGoalFreeGap(_ day: DayKey) -> Bool {
        guard days[day] == nil, let finished = finishedGoalDay else { return false }
        return day > finished
    }

    /// The day a dated khatmah plan was finished, or its end day for older saves; nil while the
    /// plan is open. From the real day, not the deadline: a finish on 26 Ramadan bridged nothing
    /// before Eid, and a finish after Eid forgave the days missed on the way (r34).
    private var finishedGoalDay: DayKey? {
        guard case let .khatmah(count, _, end, _) = goal, goalRoundsCompleted >= count else { return nil }
        return goalFinishedOnStore ?? end
    }

    /// Consecutive completed days ending today (or yesterday, if today isn't done yet).
    /// Paused days bridge the streak without adding to it.
    public func streak(asOf today: DayKey) -> Int {
        var day = today
        if !(days[day]?.isComplete ?? false) { day = day.previous }
        var count = 0
        var guardDays = 0
        while guardDays < 5000 {
            guardDays += 1
            if !pausedDays.contains(day), days[day]?.target != 0, !isGoalFreeGap(day) {
                guard days[day]?.isComplete == true else { break }
                count += 1
            }
            day = day.previous
        }
        return count
    }

    /// Best streak ever, for statistics.
    public func longestStreak() -> Int {
        let sorted = days.keys.sorted()
        guard let first = sorted.first, let last = sorted.last else { return 0 }
        var best = 0, current = 0
        var day = first
        while day <= last {
            if !pausedDays.contains(day), days[day]?.target != 0, !isGoalFreeGap(day) {
                current = days[day]?.isComplete == true ? current + 1 : 0
                best = max(best, current)
            }
            day = day.next
        }
        return best
    }
}
