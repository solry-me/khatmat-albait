import Foundation

/// How far a khatmah goal has come, for Home's khatmah card: one bar across every round in the
/// plan, with counts for both the current round and the plan.
public struct KhatmahProgress: Equatable, Sendable {
    /// 0...1 across the whole plan (all rounds). 1 once complete.
    public let fraction: Double
    /// Fully covered juz in the current round, 0...29 while reading.
    /// 30 once complete.
    public let juzInRound: Int
    /// The round being read, from 1. Equal to the plan's count once complete.
    public let round: Int
    /// Every round in the plan has been read.
    public let isComplete: Bool

    public var juzRead: Int { (round - 1) * Quran.juzCount + juzInRound }

    public init(fraction: Double, juzInRound: Int, round: Int, isComplete: Bool) {
        self.fraction = fraction; self.juzInRound = juzInRound; self.round = round; self.isComplete = isComplete
    }
}

public extension WirdPlanner {
    /// A daily goal shows only the open round. A dated plan includes its finished rounds too.
    static func khatmahProgress(for state: WirdState, quran: Quran = .shared) -> KhatmahProgress {
        if case let .khatmah(count, _, _, _) = state.goal {
            return khatmahProgress(covered: state.khatmahPages, rounds: state.goalRoundsCompleted,
                                   khatmahs: count, quran: quran)
        }
        return khatmahProgress(covered: state.khatmahPages, rounds: 0, khatmahs: 1, quran: quran)
    }

    /// For a sequential reading from page 1. Home uses the state overload to account for gaps.
    static func khatmahProgress(pagesRead: Int, khatmahs: Int, quran: Quran = .shared) -> KhatmahProgress {
        let pages = max(0, pagesRead)
        return khatmahProgress(covered: Set(1..<(1 + pages % Quran.pageCount)),
                               rounds: pages / Quran.pageCount, khatmahs: khatmahs, quran: quran)
    }

    /// Sequential reading, using the mushaf's own juz boundaries.
    static func khatmahJuz(pagesRead: Int, khatmahs: Int, quran: Quran = .shared) -> (read: Int, total: Int) {
        let progress = khatmahProgress(pagesRead: pagesRead, khatmahs: khatmahs, quran: quran)
        return (progress.juzRead, max(1, khatmahs) * Quran.juzCount)
    }

    private static func khatmahProgress(covered: Set<Int>, rounds: Int, khatmahs: Int,
                                        quran: Quran) -> KhatmahProgress {
        let count = max(1, khatmahs)
        let total = count * Quran.pageCount
        let read = rounds * Quran.pageCount + covered.count
        guard read < total else { return KhatmahProgress(fraction: 1, juzInRound: Quran.juzCount, round: count, isComplete: true) }
        return KhatmahProgress(fraction: Double(read) / Double(total),
                               juzInRound: khatmahJuz(covered: covered, quran: quran),
                               round: rounds + 1, isComplete: false)
    }

    /// A juz can start or end partway through a page. Count it only when every page it
    /// touches is covered, even when the reader worked through the juz out of order.
    private static func khatmahJuz(covered: Set<Int>, quran: Quran) -> Int {
        (1...Quran.juzCount).filter { quran.pages(inJuz: $0).allSatisfy(covered.contains) }.count
    }
}
