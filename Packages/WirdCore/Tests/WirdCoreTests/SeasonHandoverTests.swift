import XCTest
@testable import WirdCore

/// Ramadan into Eid (r33 journey #1, #5, #7).
final class SeasonHandoverTests: XCTestCase {
    let start = DayKey(year: 2027, month: 2, day: 8)          // 1 Ramadan 1448 (29 days)
    var end: DayKey { start.adding(days: 28) }
    var eid: DayKey { start.adding(days: 29) }

    /// A Ramadan khatmah with `pages` read, spread over the month.
    func ramadan(read pages: Int) -> WirdState {
        var s = WirdState(goal: .khatmah(count: 1, start: start, end: end))
        for p in 0..<pages { s.markRead(page: p + 1, day: start.adding(days: p * 29 / max(1, pages))) }
        return s
    }

    func testLeftoverOnlyAfterTheFinishDayAndWhileUnfinished() {
        let behind = ramadan(read: 480)
        XCTAssertNil(behind.pagesLeftAfterFinishDay(on: end))
        XCTAssertEqual(behind.pagesLeftAfterFinishDay(on: eid), 124)
        XCTAssertFalse(behind.isKhatmahGoalFinished)

        let done = ramadan(read: Quran.pageCount)
        XCTAssertNil(done.pagesLeftAfterFinishDay(on: eid))
        XCTAssertTrue(done.isKhatmahGoalFinished)

        var daily = WirdState(goal: .daily(pages: 5))
        daily.markRead(page: 1, day: eid)
        XCTAssertNil(daily.pagesLeftAfterFinishDay(on: eid))
        XCTAssertFalse(daily.isKhatmahGoalFinished)
    }

    func testKeepPaceFinishKeepsTheRamadanPace() throws {
        let s = ramadan(read: 480)
        let moved = try XCTUnwrap(WirdPlanner.keepPaceFinish(for: s.goal, on: eid, pagesReadBefore: s.goalPagesCovered))
        XCTAssertEqual(moved.end, eid.adding(days: 5))          // 6 Shawwal
        XCTAssertEqual(moved.perDay, 21)

        // Moving the finish there sets that target today.
        var t = s
        t.moveFinish(to: moved.end, today: eid)
        XCTAssertEqual(t.record(for: eid).target, 21)
        XCTAssertNil(t.pagesLeftAfterFinishDay(on: eid))

        // A handful left: one day.
        let nearly = ramadan(read: 600)
        let short = try XCTUnwrap(WirdPlanner.keepPaceFinish(for: nearly.goal, on: eid, pagesReadBefore: nearly.goalPagesCovered))
        XCTAssertEqual(short.end, eid)
        XCTAssertEqual(short.perDay, 4)
    }

    func testKeepPaceFinishNeedsAPassedUnfinishedKhatmah() {
        let s = ramadan(read: 480)
        XCTAssertNil(WirdPlanner.keepPaceFinish(for: s.goal, on: end, pagesReadBefore: s.goalPagesCovered))
        XCTAssertNil(WirdPlanner.keepPaceFinish(for: s.goal, on: eid, pagesReadBefore: Quran.pageCount))
        XCTAssertNil(WirdPlanner.keepPaceFinish(for: .daily(pages: 5), on: eid, pagesReadBefore: 0))
    }

    func testFinishedKhatmahLeavesNothingSet() {
        var s = ramadan(read: Quran.pageCount)
        XCTAssertEqual(s.record(for: start.adding(days: 30)).target, 0)
        s.setGoal(.daily(pages: 5), today: start.adding(days: 30))
        XCTAssertEqual(s.record(for: start.adding(days: 30)).target, 5)
        XCTAssertFalse(s.isKhatmahGoalFinished)
    }

    func testEidMoonOnlyOnTheEveningOfThe29th() {
        XCTAssertTrue(Season.ramadan(day: 29, length: 29, tonight: nil).awaitsEidMoon(afterMaghrib: true))
        XCTAssertFalse(Season.ramadan(day: 29, length: 29, tonight: nil).awaitsEidMoon(afterMaghrib: false))
        XCTAssertTrue(Season.ramadan(day: 29, length: 30, tonight: 30).awaitsEidMoon(afterMaghrib: true))
        XCTAssertFalse(Season.ramadan(day: 29, length: 30, tonight: 30).awaitsEidMoon(afterMaghrib: false))
        // A 30-day month: its last evening is surely Eid night.
        XCTAssertFalse(Season.ramadan(day: 30, length: 30, tonight: nil).awaitsEidMoon(afterMaghrib: true))
        XCTAssertFalse(Season.ramadan(day: 28, length: 29, tonight: 29).awaitsEidMoon(afterMaghrib: true))
        XCTAssertFalse(Season.eid(day: 1).awaitsEidMoon(afterMaghrib: true))
    }

    func testSeasonOnThe29thHasNoTonight() throws {
        let hijri = HijriCalendar(timeZone: TimeZone(identifier: "Asia/Riyadh")!)
        let window = try XCTUnwrap(hijri.ramadan(ofHijriYear: 1448))
        let length = window.end.days(since: window.start) + 1
        try XCTSkipUnless(length == 29, "Umm al-Qura 1448 Ramadan is expected to have 29 days")
        XCTAssertTrue(hijri.season(on: window.end).awaitsEidMoon(afterMaghrib: true))
    }
}
