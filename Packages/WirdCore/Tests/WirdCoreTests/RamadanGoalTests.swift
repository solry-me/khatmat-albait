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

    func testOldSavedPlanRecoversTheOriginalYearAndWeekExtension() throws {
        let json = #"{"khatmah":{"count":1,"start":"2027-02-08","end":"2027-03-15"}}"#
        let legacy = try JSONDecoder().decode(WirdGoal.self, from: Data(json.utf8))
        XCTAssertEqual(legacy.adjustedRamadan(from: earlier, to: earlier, pending: false),
                       .khatmah(count: 1, start: start, end: end.adding(days: 6),
                                deadline: .ramadan(year: 1448, extraDays: 7)))
    }
}
