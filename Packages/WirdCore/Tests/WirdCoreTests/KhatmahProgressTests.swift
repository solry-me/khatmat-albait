import XCTest
@testable import WirdCore

/// Home's khatmah card: the bar, the juz read this round, the round, and done.
final class KhatmahProgressTests: XCTestCase {
    func progress(_ read: Int, of count: Int) -> KhatmahProgress {
        WirdPlanner.khatmahProgress(pagesRead: read, khatmahs: count)
    }

    func testNothingReadYet() {
        XCTAssertEqual(progress(0, of: 1), KhatmahProgress(fraction: 0, juzInRound: 0, round: 1, isComplete: false))
        XCTAssertEqual(progress(0, of: 2), KhatmahProgress(fraction: 0, juzInRound: 0, round: 1, isComplete: false))
    }

    func testOneKhatmah() {
        XCTAssertEqual(progress(19, of: 1).juzInRound, 0)      // not a whole juz yet
        XCTAssertEqual(progress(21, of: 1).juzInRound, 1)
        XCTAssertEqual(progress(302, of: 1), KhatmahProgress(fraction: 0.5, juzInRound: 15, round: 1, isComplete: false))
        XCTAssertEqual(progress(603, of: 1).juzInRound, 29)    // a page short is not 30 juz
        XCTAssertFalse(progress(603, of: 1).isComplete)
        XCTAssertEqual(progress(603, of: 1).round, 1)
        XCTAssertEqual(progress(604, of: 1), KhatmahProgress(fraction: 1, juzInRound: 30, round: 1, isComplete: true))
    }

    func testTwoKhatmahsCountTheJuzOfThisRoundOnly() {
        XCTAssertEqual(progress(302, of: 2), KhatmahProgress(fraction: 0.25, juzInRound: 15, round: 1, isComplete: false))
        // The first round just finished: the bar is half full and the words start over.
        XCTAssertEqual(progress(604, of: 2), KhatmahProgress(fraction: 0.5, juzInRound: 0, round: 2, isComplete: false))
        XCTAssertEqual(progress(906, of: 2), KhatmahProgress(fraction: 0.75, juzInRound: 15, round: 2, isComplete: false))
        XCTAssertEqual(progress(1207, of: 2).juzInRound, 29)
        XCTAssertEqual(progress(1208, of: 2), KhatmahProgress(fraction: 1, juzInRound: 30, round: 2, isComplete: true))
    }

    func testReadingPastThePlanStaysComplete() {
        XCTAssertEqual(progress(700, of: 1), KhatmahProgress(fraction: 1, juzInRound: 30, round: 1, isComplete: true))
        XCTAssertEqual(progress(5000, of: 3), KhatmahProgress(fraction: 1, juzInRound: 30, round: 3, isComplete: true))
    }

    func testBadInputIsHarmless() {
        XCTAssertEqual(progress(-5, of: 1), progress(0, of: 1))
        XCTAssertEqual(progress(302, of: 0), progress(302, of: 1))   // a plan always has one round
    }

    /// Page by page through three rounds: the bar only grows and stays in 0...1, the juz count
    /// stays in 0...29 and only resets when a new round starts, and done comes on the last page.
    func testEveryPageThroughThreeRounds() {
        var last = progress(0, of: 3)
        for read in 1...(3 * Quran.pageCount) {
            let p = progress(read, of: 3)
            XCTAssertGreaterThan(p.fraction, last.fraction, "\(read)")
            XCTAssertLessThanOrEqual(p.fraction, 1)
            XCTAssertEqual(p.isComplete, read == 3 * Quran.pageCount, "\(read)")
            if !p.isComplete {
                XCTAssertTrue((0...29).contains(p.juzInRound), "\(read)")
                XCTAssertEqual(p.round, read / Quran.pageCount + 1)
                if p.round == last.round {
                    XCTAssertTrue(p.juzInRound == last.juzInRound || p.juzInRound == last.juzInRound + 1, "\(read)")
                } else {
                    XCTAssertEqual(p.juzInRound, 0, "a new round starts at 0 juz")
                    XCTAssertEqual(p.round, last.round + 1)
                }
            }
            last = p
        }
    }

    /// Following the reading plan through Ramadan, the card ends complete on the last day.
    func testMatchesTheStateAsThePlanIsFollowed() {
        let start = DayKey(year: 2027, month: 2, day: 8)
        var s = WirdState(goal: .khatmah(count: 1, start: start, end: start.adding(days: 29)))
        var page = 1
        for i in 0..<30 {
            let day = start.adding(days: i)
            for _ in 0..<s.record(for: day).target where page <= Quran.pageCount { s.markRead(page: page, day: day); page += 1 }
            let p = WirdPlanner.khatmahProgress(for: s)
            XCTAssertEqual(p.isComplete, i == 29, "day \(i + 1)")
            if i == 14 {   // half way: 15 days of 20 pages; 300 pages is just short of 15 juz (302)
                XCTAssertEqual(s.goalPagesRead, 300)
                XCTAssertEqual(p.juzInRound, 14)
            }
        }
    }

    func testJuzAcrossThePlanMatchesTheBar() {
        func juz(_ read: Int, of k: Int) -> [Int] { let j = WirdPlanner.khatmahJuz(pagesRead: read, khatmahs: k); return [j.read, j.total] }
        XCTAssertEqual(juz(0, of: 1), [0, 30])
        XCTAssertEqual(juz(302, of: 1), [15, 30])
        XCTAssertEqual(juz(906, of: 2), [45, 60])
        XCTAssertEqual(juz(5000, of: 2), [60, 60])     // never past the plan
        XCTAssertEqual(juz(-3, of: 0), [0, 30])
    }

    func testOutOfOrderPagesOnlyCountWholeJuz() {
        let day = DayKey(year: 2027, month: 2, day: 8)
        var state = WirdState(goal: .daily(pages: 21))
        for page in 1...21 where page != 3 { state.markRead(page: page, day: day) }
        state.markRead(page: 45, day: day)
        XCTAssertEqual(WirdPlanner.khatmahProgress(for: state).juzRead, 0)
        state.markRead(page: 3, day: day)
        XCTAssertEqual(WirdPlanner.khatmahProgress(for: state).juzRead, 1)
    }

    func testJuzFollowTheMushafsOwnBoundaries() {
        func juz(_ read: Int) -> Int { WirdPlanner.khatmahJuz(pagesRead: read, khatmahs: 1).read }
        XCTAssertEqual(juz(20), 0)
        XCTAssertEqual(juz(21), 1)          // juz 1 is pages 1 to 21
        XCTAssertEqual(juz(300), 14)
        XCTAssertEqual(juz(301), 15)        // juz 16 opens on page 302
        XCTAssertEqual(juz(603), 29)
        XCTAssertEqual(juz(604), 30)
    }
}

