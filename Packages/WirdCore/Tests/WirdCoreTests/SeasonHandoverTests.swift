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
        XCTAssertNil(t.ramadanLeftover(on: moved.end.next, season: .shawwal(day: 7)))
        XCTAssertEqual(t.record(for: moved.end.next).target, 21)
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

    /// Two rounds from 1 Ramadan, with `pages` read in order (past 604 the second round).
    func twoRounds(read pages: Int) -> WirdState {
        var s = WirdState(goal: .khatmah(count: 2, start: start, end: end))
        for p in 0..<pages {
            s.markRead(page: p % Quran.pageCount + 1, day: start.adding(days: p * 29 / max(1, pages)))
        }
        return s
    }

    func testLighterFinishKeepsTheRoundAtAboutFivePages() throws {
        let s = ramadan(read: 480)
        let keep = try XCTUnwrap(WirdPlanner.keepPaceFinish(for: s.goal, on: eid, pagesReadBefore: s.goalPagesCovered))
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: s.goal, on: eid, pagesReadBefore: s.goalPagesCovered))
        XCTAssertEqual(light.end, eid.adding(days: 24))         // 25 Shawwal
        XCTAssertEqual(light.perDay, 5)
        XCTAssertLessThan(light.perDay, keep.perDay)

        var t = s
        t.moveFinish(to: light.end, today: eid)
        XCTAssertEqual(t.record(for: eid).target, 5)
        guard case let .khatmah(count, _, newEnd, _) = t.goal else { return XCTFail("still a khatmah") }
        XCTAssertEqual(count, 1)
        XCTAssertEqual(newEnd, light.end)
        XCTAssertEqual(t.goalPagesCovered, 480)
        // Accepted: nothing is left over past a finish day, so Home's row goes.
        XCTAssertNil(t.pagesLeftAfterFinishDay(on: eid))
        XCTAssertNil(WirdPlanner.keepPaceFinish(for: t.goal, on: eid, pagesReadBefore: t.goalPagesCovered))
    }

    func testLighterPaceSurvivesReloadAndMissingTheLastFiveDays() throws {
        var state = ramadan(read: 480)
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: state.goal, on: eid, pagesReadBefore: 480))
        state.moveFinish(to: light.end, today: eid)
        for n in 0..<100 { state.markRead(page: 481 + n, day: eid.adding(days: n / 5)) }
        state = try JSONDecoder().decode(WirdState.self, from: JSONEncoder().encode(state))

        let overdue = light.end.next
        XCTAssertEqual(state.goalPagesCovered, 580)
        XCTAssertEqual(state.pagesLeftAfterFinishDay(on: overdue), 24)
        XCTAssertNil(state.ramadanLeftover(on: overdue, season: .shawwal(day: 26)))
        XCTAssertEqual(state.record(for: overdue).target, 5)
        let next = try XCTUnwrap(WirdPlanner.keepPaceFinish(for: state.goal, on: overdue, pagesReadBefore: 580))
        XCTAssertEqual(next.perDay, 5)
        XCTAssertEqual(next.end, overdue.adding(days: 4))
        XCTAssertNil(WirdPlanner.lighterFinish(for: state.goal, on: overdue, pagesReadBefore: 580))
    }

    func testThreeRoundsFinishBeforeNextRamadanChoicesOpen() throws {
        let calendar = HijriCalendar(timeZone: PrayerLocation.makkah.timeZone)
        let goal = calendar.ramadanGoal(count: 3, window: (start, end))
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: goal, on: eid, pagesReadBefore: 100))
        let next = try XCTUnwrap(calendar.ramadan(ofHijriYear: 1449))
        let firstOffer = next.start.adding(days: -45)
        XCTAssertNotNil(calendar.ramadanWindow(civil: firstOffer, reading: firstOffer))
        XCTAssertNil(calendar.ramadanWindow(civil: firstOffer.previous, reading: firstOffer.previous))
        XCTAssertLessThan(light.end, firstOffer)
        XCTAssertEqual(light.perDay, 7)
        XCTAssertEqual(light.end, eid.adding(days: 244))
        XCTAssertLessThan(light.perDay, try XCTUnwrap(WirdPlanner.keepPaceFinish(for: goal, on: eid, pagesReadBefore: 100)).perDay)
    }

    func testLighterLimitUsesObservedCalendarAndRequiresALowerTarget() throws {
        let calendar = HijriCalendar(adjustment: 2, timeZone: PrayerLocation.makkah.timeZone, ramadanLength: [1448: 30])
        let window = try XCTUnwrap(calendar.ramadan(ofHijriYear: 1448))
        let next = try XCTUnwrap(calendar.ramadan(ofHijriYear: 1449))
        let goal = calendar.ramadanGoal(count: 3, window: window)
        let cap = next.start.adding(days: -46)
        let pages = 3 * Quran.pageCount - 5 * cap.days(since: window.end)
        let exact = try XCTUnwrap(WirdPlanner.lighterFinish(for: goal, on: window.end.next,
                                                            pagesReadBefore: pages, hijri: calendar))
        XCTAssertEqual(exact.end, cap)
        XCTAssertEqual(exact.perDay, 5)
        let over = try XCTUnwrap(WirdPlanner.lighterFinish(for: goal, on: window.end.next,
                                                           pagesReadBefore: pages - 1, hijri: calendar))
        XCTAssertLessThanOrEqual(over.end, cap)
        XCTAssertEqual(over.perDay, 6)
        XCTAssertNil(WirdPlanner.lighterFinish(for: goal, on: cap, pagesReadBefore: 0, hijri: calendar))
        XCTAssertNil(WirdPlanner.lighterFinish(for: goal, on: cap.next, pagesReadBefore: 0, hijri: calendar))
    }

    func testAcceptingAfterReadingKeepsTheAdvertisedPaceThroughAWeekExtension() throws {
        var state = ramadan(read: 480)
        for p in 481...500 { state.markRead(page: p, day: eid) }
        XCTAssertEqual(state.ramadanLeftover(on: eid, season: .eid(day: 1)), 104)
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: state.goal, on: eid,
                                                            pagesReadBefore: state.goalPagesCovered(before: eid)))
        state.moveFinish(to: light.end, today: eid)
        XCTAssertEqual(state.record(for: eid).target, light.perDay)
        state.extendFinish(days: 7, today: eid.next)
        XCTAssertEqual(state.record(for: light.end.adding(days: 8)).target, 5)
        XCTAssertEqual(WirdPlanner.catchUp(for: state.goal, on: light.end, pagesReadBefore: 500)?.pace, 5)
    }

    func testBothFinishesKeepTwoRounds() throws {
        // Partway through the first of two rounds: 500 of 1208.
        let s = twoRounds(read: 500)
        XCTAssertEqual(s.pagesLeftAfterFinishDay(on: eid), 708)
        let keep = try XCTUnwrap(WirdPlanner.keepPaceFinish(for: s.goal, on: eid, pagesReadBefore: s.goalPagesCovered))
        XCTAssertEqual(keep.end, eid.adding(days: 16))          // 708 at 42 a day: 17 days
        XCTAssertEqual(keep.perDay, 42)
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: s.goal, on: eid, pagesReadBefore: s.goalPagesCovered))
        XCTAssertEqual(light.end, eid.adding(days: 141))        // 708 at 5 a day: 142 days
        XCTAssertEqual(light.perDay, 5)

        for moved in [keep.end, light.end] {
            var t = s
            t.moveFinish(to: moved, today: eid)
            guard case let .khatmah(count, _, _, _) = t.goal else { return XCTFail("still a khatmah") }
            XCTAssertEqual(count, 2)                             // Settings still says «ختمتان»
            XCTAssertEqual(t.goalPagesCovered, 500)
            XCTAssertFalse(t.isKhatmahGoalFinished)
        }

        // One round done and some of the second: the rest of the second only.
        let later = twoRounds(read: Quran.pageCount + 300)
        XCTAssertEqual(later.goalRoundsCompleted, 1)
        let rest = try XCTUnwrap(WirdPlanner.lighterFinish(for: later.goal, on: eid, pagesReadBefore: later.goalPagesCovered))
        XCTAssertEqual(rest.end, eid.adding(days: 60))          // 304 at 5 a day: 61 days
        var t = later
        t.moveFinish(to: rest.end, today: eid)
        XCTAssertEqual(t.goalRoundsCompleted, 1)
        XCTAssertEqual(t.goalPagesCovered, Quran.pageCount + 300)
    }

    func testLargeBalanceStaysAtAboutFivePages() throws {
        // Nothing read of two rounds: the whole 1208 at about 5 a day.
        let s = WirdState(goal: .khatmah(count: 2, start: start, end: end))
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: s.goal, on: eid, pagesReadBefore: 0))
        XCTAssertEqual(light.end, eid.adding(days: 241))        // 242 days
        XCTAssertEqual(light.perDay, 5)
    }

    func testNoLighterOfferForAFewPages() throws {
        // Four left: one day either way, so no "lighter" offer that asks the same.
        let nearly = ramadan(read: 600)
        XCTAssertNotNil(WirdPlanner.keepPaceFinish(for: nearly.goal, on: eid, pagesReadBefore: nearly.goalPagesCovered))
        XCTAssertNil(WirdPlanner.lighterFinish(for: nearly.goal, on: eid, pagesReadBefore: nearly.goalPagesCovered))
        // Five left: still a single day at five.
        let five = ramadan(read: 599)
        XCTAssertNil(WirdPlanner.lighterFinish(for: five.goal, on: eid, pagesReadBefore: five.goalPagesCovered))
        // Nothing to finish, or not past the finish day: no offer at all.
        let s = ramadan(read: 480)
        XCTAssertNil(WirdPlanner.lighterFinish(for: s.goal, on: end, pagesReadBefore: s.goalPagesCovered))
        XCTAssertNil(WirdPlanner.lighterFinish(for: .daily(pages: 5), on: eid, pagesReadBefore: 0))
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
