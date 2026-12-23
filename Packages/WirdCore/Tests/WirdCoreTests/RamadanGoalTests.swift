import XCTest
@testable import WirdCore

final class RamadanGoalTests: XCTestCase {
    let original = HijriCalendar(timeZone: PrayerLocation.makkah.timeZone)
    let earlier = HijriCalendar(adjustment: 1, timeZone: PrayerLocation.makkah.timeZone)
    let start = DayKey(year: 2027, month: 2, day: 8)
    let end = DayKey(year: 2027, month: 3, day: 8)

    func testPendingPlanMovesBothDatesBeforeActivation() throws {
        let goal = original.ramadanGoal(count: 1, window: (start, end))
        let saved = try JSONDecoder().decode(WirdGoal.self, from: JSONEncoder().encode(goal))
        let adjusted = saved.adjustedRamadan(from: original, to: earlier, pending: true)
        XCTAssertEqual(adjusted, earlier.ramadanGoal(count: 1, window: (start.previous, end.previous)))
        XCTAssertEqual(adjusted.adjustedRamadan(from: earlier, to: original, pending: true), goal)
    }

    func testActivePlanKeepsProgressAndExtension() {
        var state = WirdState(goal: original.ramadanGoal(count: 1, window: (start, end)))
        state.markRead(page: 1, day: start)
        state.markRead(page: 2, day: end.previous)
        state.extendFinish(days: 7, today: end.previous)
        state.adjustRamadan(from: original, to: earlier, today: end.previous)
        XCTAssertEqual(state.goal, .khatmah(count: 1, start: start, end: end.adding(days: 6),
                                            deadline: .ramadan(year: 1448, extraDays: 7)))
        XCTAssertEqual(state.goalPagesRead, 2)
        XCTAssertEqual(state.days[end.previous]?.pages, [2])
        XCTAssertEqual(state.days[end.previous]?.target, 75)
        state.moveFinish(to: end, today: end.previous)
        state.adjustRamadan(from: earlier, to: original, today: end.previous)
        XCTAssertEqual(state.goal, .khatmah(count: 1, start: start, end: end))
    }

    func testAKhatmahReadToItsEndCanBePlannedAgain() throws {
        var state = WirdState(goal: original.ramadanGoal(count: 1, window: (start, end)))
        XCTAssertTrue(state.follows(state.goal, waiting: nil, hijri: original))
        for page in 1...Quran.pageCount { state.markRead(page: page, day: start.adding(days: page / 32)) }
        let today = start.adding(days: 19)
        let window = try XCTUnwrap(original.ramadanWindow(civil: today, reading: today))
        let again = original.ramadanGoal(count: 1, window: window)
        XCTAssertFalse(state.follows(again, waiting: nil, hijri: original), "ticked, it did nothing when pressed")
        state.setGoal(again, today: today)
        XCTAssertTrue(state.follows(again, waiting: nil, hijri: original))
        XCTAssertEqual(state.days[today]?.target, 60, "604 pages over the ten days left")
        // Finished, with next Ramadan's already waiting: that one is the goal.
        XCTAssertTrue(state.follows(again, waiting: again, hijri: original))
    }

    func testOldOverlappingFinishDoesNotCheckNextRamadansChoice() throws {
        let json = #"{"khatmah":{"count":3,"start":"2027-02-08","end":"2028-02-14","deadline":{"fixed":{}}}}"#
        let prior = try JSONDecoder().decode(WirdGoal.self, from: Data(json.utf8))
        let day = DayKey(year: 2028, month: 1, day: 27)
        let window = try XCTUnwrap(original.ramadanWindow(civil: day, reading: day))
        let offered = original.ramadanGoal(count: 3, window: window)
        XCTAssertFalse(prior.matchesGoalChoice(offered, hijri: original))
        XCTAssertTrue(offered.matchesGoalChoice(offered, hijri: original))

        // The editor still protects progress when the same year's plan starts earlier.
        let later = original.ramadanGoal(count: 3, window: (window.start.next, window.end))
        var state = WirdState(goal: offered)
        state.extendFinish(days: 7, today: window.start)
        XCTAssertTrue(state.goal.matchesGoalChoice(later, hijri: original))
        XCTAssertFalse(state.goal.matchesGoalChoice(original.ramadanGoal(count: 2, window: window), hijri: original))
    }

    func testOldSavedPlanRecoversTheOriginalYearAndWeekExtension() throws {
        let json = #"{"khatmah":{"count":1,"start":"2027-02-08","end":"2027-03-15"}}"#
        let legacy = try JSONDecoder().decode(WirdGoal.self, from: Data(json.utf8))
        XCTAssertEqual(legacy.adjustedRamadan(from: earlier, to: earlier, pending: false),
                       .khatmah(count: 1, start: start, end: end.adding(days: 6),
                                deadline: .ramadan(year: 1448, extraDays: 7)))
    }
}
