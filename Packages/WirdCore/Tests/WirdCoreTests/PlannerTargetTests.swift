import XCTest
@testable import WirdCore

/// The khatmah and daily plans: what each day asks for as the reader gets ahead or falls behind.
final class PlannerTargetTests: XCTestCase {
    /// 1 Ramadan 1448 (Umm al-Qura).
    let start = DayKey(year: 2027, month: 2, day: 8)
    func goal(_ count: Int, days: Int) -> WirdGoal { .khatmah(count: count, start: start, end: start.adding(days: days - 1)) }
    func target(_ goal: WirdGoal, day offset: Int, read: Int) -> Int {
        WirdPlanner.target(for: goal, on: start.adding(days: offset), pagesReadBefore: read)
    }

    // MARK: Fresh plans

    func testFirstDayTargetForOneAndTwoKhatmahs() {
        XCTAssertEqual(target(goal(1, days: 30), day: 0, read: 0), 20)   // 604 / 30 = 20.1
        XCTAssertEqual(target(goal(1, days: 29), day: 0, read: 0), 21)   // 604 / 29 = 20.8
        XCTAssertEqual(target(goal(2, days: 30), day: 0, read: 0), 40)   // 1208 / 30 = 40.3
        XCTAssertEqual(target(goal(2, days: 29), day: 0, read: 0), 42)   // 1208 / 29 = 41.7
        // The onboarding preview says the same as the first day.
        for (count, days) in [(1, 29), (1, 30), (2, 29), (2, 30), (3, 30)] {
            XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: count, days: days),
                           target(goal(count, days: days), day: 0, read: 0), "\(count)×\(days)")
        }
    }

    func testPagesPerDayNeverAsksForNothing() {
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 1, days: 0), 604)     // treated as one day
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 1, days: -4), 604)
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 1, days: 2000), 1)    // 0.3 rounds up to the floor of 1
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 1, days: 604), 1)
    }

    /// Following each day's target to the letter finishes exactly on the last day, and no day
    /// strays more than a page from the even pace.
    func testFollowingThePlanFinishesOnTheLastDay() {
        for count in 1...3 {
            for days in [29, 30] {
                let g = goal(count, days: days)
                let pace = WirdPlanner.pagesPerDay(khatmahs: count, days: days)
                var read = 0
                for offset in 0..<days {
                    let t = target(g, day: offset, read: read)
                    XCTAssertTrue((pace - 1)...(pace + 1) ~= t, "\(count)×\(days) day \(offset): \(t) vs pace \(pace)")
                    read += t
                }
                XCTAssertEqual(read, count * Quran.pageCount, "\(count)×\(days)")
                XCTAssertEqual(target(g, day: days, read: read), 0, "nothing left the day after")
            }
        }
    }

    // MARK: The window

    func testBeforeTheStartThePlanIsTheWholeWindow() {
        let g = goal(1, days: 30)
        XCTAssertEqual(target(g, day: -5, read: 0), 20)
        // Pages read before Ramadan lighten the whole month.
        XCTAssertEqual(target(g, day: -1, read: 40), 19)   // 564 / 30 = 18.8
        XCTAssertEqual(target(g, day: 0, read: 40), 19)
    }

    /// The last day asks for what is left, but never more than one mushaf: a page counts once a
    /// day, so a bigger target could never be met.
    func testLastDayAsksForWhatIsLeftUpToOneMushaf() {
        for count in [1, 2] {
            let g = goal(count, days: 30)
            for read in stride(from: 0, to: count * Quran.pageCount, by: 37) {
                let left = count * Quran.pageCount - read
                XCTAssertEqual(target(g, day: 29, read: read), min(Quran.pageCount, left), "\(count) khatmah, \(read) read")
            }
        }
    }

    // MARK: Ahead and behind

    func testReadingAheadLightensTheDaysLeft() {
        let g = goal(1, days: 30)
        // Day 10 (9 days done). On pace would be 180 read.
        XCTAssertEqual(target(g, day: 9, read: 180), 20)
        XCTAssertEqual(target(g, day: 9, read: 300), 14)   // 304 / 21 = 14.5 -> 14
        XCTAssertEqual(target(g, day: 9, read: 590), 1)    // 14 / 21 = 0.7 -> 1
        // A tiny remainder still asks for a page, never zero, until the khatmah is done.
        XCTAssertEqual(target(g, day: 9, read: 603), 1)
        XCTAssertEqual(target(g, day: 9, read: 604), 0)
        XCTAssertEqual(target(g, day: 9, read: 700), 0)    // extra reading never goes negative
    }

    func testFallingBehindSpreadsTheMissedPagesOverTheDaysLeft() {
        let one = goal(1, days: 30)
        XCTAssertEqual(target(one, day: 15, read: 100), 34)   // 504 / 15 = 33.6
        XCTAssertEqual(target(one, day: 25, read: 100), 101)  // 504 / 5 = 100.8
        XCTAssertEqual(target(one, day: 29, read: 100), 504)  // the last day: all of it
        let two = goal(2, days: 30)
        XCTAssertEqual(target(two, day: 15, read: 604), 40)   // one round done, 604 over 15 days = 40.3
        XCTAssertEqual(target(two, day: 15, read: 400), 54)   // 808 / 15 = 53.9
    }

    // MARK: After the end

    func testTheDayAfterTheEndCarriesOnAtTheOriginalPace() {
        let one = goal(1, days: 30)          // pace 20
        XCTAssertEqual(target(one, day: 30, read: 500), 20)
        XCTAssertEqual(target(one, day: 30, read: 590), 14)  // less than a day's pace left
        XCTAssertEqual(target(one, day: 30, read: 604), 0)
        XCTAssertEqual(target(one, day: 400, read: 0), 20)   // long after, still the same calm pace
        let two = goal(2, days: 30)          // pace 40
        XCTAssertEqual(target(two, day: 30, read: 1000), 40)
        XCTAssertEqual(target(two, day: 31, read: 1200), 8)
        XCTAssertEqual(target(two, day: 31, read: 1208), 0)
        XCTAssertEqual(target(two, day: 31, read: 1300), 0)
    }

    // MARK: Daily

    func testDailyGoalIgnoresTheDayAndTheHistory() {
        for offset in [-30, 0, 15, 400] {
            for read in [0, 10, 604, 5000] {
                XCTAssertEqual(target(.daily(pages: 7), day: offset, read: read), 7)
            }
        }
        XCTAssertEqual(target(.daily(pages: 0), day: 0, read: 0), 1)
        XCTAssertEqual(target(.daily(pages: -3), day: 0, read: 0), 1)
        XCTAssertFalse(WirdGoal.daily(pages: 7).isKhatmah)
        XCTAssertTrue(goal(1, days: 30).isKhatmah)
    }
}

/// «تعويض»: the kind note when a khatmah has fallen behind, and its one button, «أخّر الختم أسبوعًا».
final class CatchUpTests: XCTestCase {
    let start = DayKey(year: 2027, month: 2, day: 8)
    var end: DayKey { start.adding(days: 28) }   // 29 days, pace 21
    var goal: WirdGoal { .khatmah(count: 1, start: start, end: end) }

    func testOnlyInsideTheWindow() {
        // 0 read long after the start would be far behind, but outside the window there is no note.
        XCTAssertNil(WirdPlanner.catchUp(for: goal, on: start.previous, pagesReadBefore: 0))
        XCTAssertNil(WirdPlanner.catchUp(for: goal, on: end.next, pagesReadBefore: 0))
        XCTAssertNotNil(WirdPlanner.catchUp(for: goal, on: end, pagesReadBefore: 0))
        XCTAssertNil(WirdPlanner.catchUp(for: .daily(pages: 20), on: start.adding(days: 10), pagesReadBefore: 0))
    }

    func testRoundingIsNotFallingBehind() {
        let day11 = start.adding(days: 10)   // 19 days left
        // 418 left / 19 = 22: one page over pace is rounding.
        XCTAssertNil(WirdPlanner.catchUp(for: goal, on: day11, pagesReadBefore: 186))
        // 437 left / 19 = 23: two over pace is behind. A week more: 437 / 26 = 16.8.
        XCTAssertEqual(WirdPlanner.catchUp(for: goal, on: day11, pagesReadBefore: 167),
                       CatchUp(perDay: 23, pace: 21, daysLeft: 19, perDayIfExtended: 17))
        // Ahead of pace: nothing to say.
        XCTAssertNil(WirdPlanner.catchUp(for: goal, on: day11, pagesReadBefore: 400))
        // Finished: nothing to say.
        XCTAssertNil(WirdPlanner.catchUp(for: goal, on: day11, pagesReadBefore: 604))
    }

    func testLastDay() {
        let c = WirdPlanner.catchUp(for: goal, on: end, pagesReadBefore: 500)
        XCTAssertEqual(c, CatchUp(perDay: 104, pace: 21, daysLeft: 1, perDayIfExtended: 13))   // 104 / 8
    }

    func testTwoKhatmahs() {
        let two = WirdGoal.khatmah(count: 2, start: start, end: end)   // pace 42
        let c = WirdPlanner.catchUp(for: two, on: start.adding(days: 14), pagesReadBefore: 400)
        // 808 left over 15 days = 53.9; with a week more, 808 / 22 = 36.7.
        XCTAssertEqual(c, CatchUp(perDay: 54, pace: 42, daysLeft: 15, perDayIfExtended: 37))
    }

    /// The button promises «X a day»; after moving the finish a week later (what
    /// AppModel.moveFinishAWeekLater does) today's target must be exactly that.
    func testMovingTheFinishAWeekLaterGivesThePromisedTarget() throws {
        for (offset, readBefore, readToday) in [(11, 120, 0), (11, 120, 5), (3, 10, 0), (20, 200, 30), (28, 300, 0)] {
            let today = start.adding(days: offset)
            var s = WirdState(goal: goal)
            for page in 1...readBefore { s.markRead(page: page, day: start) }
            _ = s.record(for: today)
            for p in 0..<readToday { s.markRead(page: 300 + p, day: today) }
            let c = try XCTUnwrap(WirdPlanner.catchUp(for: s.goal, on: today,
                                                      pagesReadBefore: s.goalPagesCovered(before: today)),
                                  "day \(offset)")
            s.moveFinish(to: end.adding(days: 7), today: today)
            XCTAssertEqual(s.goal, .khatmah(count: 1, start: start, end: end.adding(days: 7)))
            XCTAssertEqual(s.days[today]?.target, c.perDayIfExtended, "day \(offset)")
            XCTAssertEqual(s.goalPagesRead, readBefore + readToday, "nothing read is lost")
            XCTAssertEqual(s.days[today]?.pages.count, readToday)
        }
    }

    func testMovingTheFinishCanCompleteToday() {
        let today = start.adding(days: 11)
        var s = WirdState(goal: goal)
        for page in 1...120 { s.markRead(page: page, day: start) }
        XCTAssertEqual(s.record(for: today).target, 27)
        for p in 121...140 { s.markRead(page: p, day: today) }
        XCTAssertFalse(s.days[today]!.isComplete)
        s.moveFinish(to: end.adding(days: 7), today: today)
        XCTAssertEqual(s.days[today]?.target, 19)        // 484 / 25
        XCTAssertTrue(s.days[today]!.isComplete)          // 20 already read today
        XCTAssertNotNil(s.days[today]?.completedAt)
        // Moving it back makes today unfinished again.
        s.moveFinish(to: end, today: today)
        XCTAssertEqual(s.days[today]?.target, 27)
        XCTAssertFalse(s.days[today]!.isComplete)
    }

    func testMovingTheFinishOfADailyGoalDoesNothing() {
        var s = WirdState(goal: .daily(pages: 5))
        s.moveFinish(to: end, today: start)
        XCTAssertEqual(s.goal, .daily(pages: 5))
        XCTAssertTrue(s.days.isEmpty)
    }
}
