import Foundation

/// How far a khatmah goal has come, for Home's khatmah card: one bar across every round in the
/// plan, and words that count the juz read in the current round alone.
public struct KhatmahProgress: Equatable, Sendable {
    /// 0...1 across the whole plan (all rounds). 1 once complete.
    public let fraction: Double
    /// Juz read in the current round, 0...29 while reading (by page count: 604 pages make 30 juz).
    /// 30 once complete.
    public let juzInRound: Int
    /// The round being read, from 1. Equal to the plan's count once complete.
    public let round: Int
    /// Every round in the plan has been read.
    public let isComplete: Bool

    public init(fraction: Double, juzInRound: Int, round: Int, isComplete: Bool) {
        self.fraction = fraction; self.juzInRound = juzInRound; self.round = round; self.isComplete = isComplete
    }
}

public extension WirdPlanner {
    /// - Parameters:
    ///   - pagesRead: goal pages read since the goal was set (`WirdState.goalPagesRead`).
    ///   - khatmahs: how many times the plan reads the whole Quran.
    /// 1 khatmah, 302 read -> half the bar, 15 juz, round 1. 2 khatmahs, 604 read -> half the bar,
    /// 0 juz, round 2.
    static func khatmahProgress(pagesRead: Int, khatmahs: Int) -> KhatmahProgress {
        let read = max(0, pagesRead)
        let count = max(1, khatmahs)
        let total = count * Quran.pageCount
        guard read < total else { return KhatmahProgress(fraction: 1, juzInRound: Quran.juzCount, round: count, isComplete: true) }
        return KhatmahProgress(fraction: Double(read) / Double(total),
                               juzInRound: (read % Quran.pageCount) * Quran.juzCount / Quran.pageCount,
                               round: read / Quran.pageCount + 1,
                               isComplete: false)
    }

    /// Juz read across the whole plan and the plan's total (30 per khatmah): 2 khatmahs, 906 read
    /// -> 45 of 60. Within a round the count follows the mushaf's own juz, for a reader going in
    /// order: page 301 finishes juz 15, since juz 16 opens on page 302 (equal shares of 604 pages
    /// would say 14). A juz that ends mid-page is finished with that page.
    static func khatmahJuz(pagesRead: Int, khatmahs: Int, quran: Quran = .shared) -> (read: Int, total: Int) {
        let count = max(1, khatmahs)
        let read = min(max(0, pagesRead), count * Quran.pageCount)
        let page = read % Quran.pageCount
        let inRound = (1...Quran.juzCount).filter { quran.pages(inJuz: $0).upperBound <= page }.count
        return ((read / Quran.pageCount) * Quran.juzCount + inRound, count * Quran.juzCount)
    }
}
