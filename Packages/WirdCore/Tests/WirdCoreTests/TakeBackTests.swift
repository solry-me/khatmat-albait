import XCTest
@testable import WirdCore

/// «تراجُع»: one mark goes back, whatever else happened since.
final class TakeBackTests: XCTestCase {
    private let day = DayKey(year: 2027, month: 1, day: 20)

    private func marked(_ page: Int, on day: DayKey, in state: inout WirdState) -> WirdState.PageReceipt {
        let before = state
        _ = state.markRead(page: page, day: day)
        return state.receipt(for: page, on: day, since: before)!
    }

    func testStraightAwayItIsAsItWas() {
        var s = WirdState(goal: .daily(pages: 5))
        for p in 1...4 { s.markRead(page: p, day: day) }
        let before = s
        let r = marked(5, on: day, in: &s)
        XCTAssertTrue(s.days[day]!.isComplete)
        s.takeBack(r)
        XCTAssertEqual(s, before)
        XCTAssertFalse(s.days[day]!.isComplete)
    }

    func testAPrayerTickedSinceStays() {
        var s = WirdState(goal: .daily(pages: 5))
        let r = marked(1, on: day, in: &s)
        s.togglePrayer(.fajr, day: day)
        s.takeBack(r)
        XCTAssertEqual(s.days[day]!.pages, [])
        XCTAssertEqual(s.days[day]!.prayers, [.fajr])
        XCTAssertEqual(s.nextPage, 1)
        XCTAssertFalse(s.khatmahPages.contains(1))
    }

    /// Marked before Fajr, taken back after it, read again: once, on the new day.
    func testAcrossFajrThePageCountsOnce() {
        var s = WirdState(goal: .daily(pages: 5))
        let r = marked(10, on: day, in: &s)
        _ = s.record(for: day.next)
        s.takeBack(r)
        s.markRead(page: 10, day: day.next)
        XCTAssertEqual(s.days[day]!.pages, [])
        XCTAssertEqual(s.days[day.next]!.pages, [10])
        XCTAssertEqual(s.goalPagesRead, 1)
        XCTAssertEqual(s.khatmahPages, [10])
    }

    func testAPageReadBeforeKeepsItsPlaceInTheKhatmah() {
        var s = WirdState(goal: .daily(pages: 5))
        s.markRead(page: 7, day: day)
        let r = marked(7, on: day.next, in: &s)
        s.takeBack(r)
        XCTAssertEqual(s.days[day]!.pages, [7])
        XCTAssertEqual(s.days[day.next]!.pages, [])
        XCTAssertTrue(s.khatmahPages.contains(7), "covered the day before")
    }

    func testTheBookmarkStaysWhereItWentSince() {
        var s = WirdState(goal: .daily(pages: 5))
        let r = marked(3, on: day, in: &s)
        s.markRead(page: 40, day: day)
        s.takeBack(r)
        XCTAssertEqual(s.nextPage, 41)
        XCTAssertEqual(s.days[day]!.pages, [40])
    }

    func testAnyOrderOfTakingBackEndsWhereItBegan() {
        var s = WirdState(goal: .khatmah(count: 1, start: day, end: day.adding(days: 28)))
        _ = s.record(for: day)
        let before = s
        let receipts = (1...30).map { marked($0, on: day, in: &s) }
        for r in receipts.reversed() { s.takeBack(r) }
        XCTAssertEqual(s.days[day]!.pages, [])
        XCTAssertEqual(s.khatmahPages, before.khatmahPages)
        XCTAssertEqual(s.goalPagesRead, 0)
        XCTAssertEqual(s.nextPage, 1)
        XCTAssertNil(s.days[day]!.completedAt)
        XCTAssertEqual(s.days[day]!.target, before.days[day]!.target)
    }

    func testAnEarlierKhatmahIsNeverReopened() {
        var s = WirdState(goal: .daily(pages: 5))
        for p in 1...603 { s.markRead(page: p, day: day) }
        let before = s
        s.markRead(page: 1, day: day.next)
        let r = s.receipt(for: 1, on: day.next, since: before)!
        s.markRead(page: 604, day: day.next)
        XCTAssertEqual(s.khatmahsCompleted, 1)
        s.takeBack(r)
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertEqual(s.days[day.next]!.pages, [604])
    }
}
