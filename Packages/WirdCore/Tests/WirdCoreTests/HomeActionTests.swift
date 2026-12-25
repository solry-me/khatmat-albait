import XCTest
@testable import WirdCore

/// Home's one big button, for every state of the day.
final class HomeActionTests: XCTestCase {
    private let today = DayKey(year: 2027, month: 2, day: 19)

    private func state(finishedPlan: Bool = false, paused: Bool = false) -> WirdState {
        var state = WirdState(goal: finishedPlan ? .khatmah(count: 1, start: today.adding(days: -20), end: today.adding(days: 9)) : .daily(pages: 5))
        if finishedPlan { for page in 1...Quran.pageCount { state.markRead(page: page, day: today.previous) } }
        if paused { state.pausedDays = [today] }
        return state
    }
    private func record(_ read: Int, of target: Int) -> DayRecord {
        var record = DayRecord(target: target)
        record.pages = Array(1..<(read + 1))
        return record
    }
    private func pause(_ slot: PrayerSlot?) -> PrayerPause { PrayerPause(slot: slot, start: .now, minutes: 20, locks: false, day: today) }

    private func action(_ state: WirdState, _ record: DayRecord, current: PrayerSlot? = nil, prayed: Set<PrayerSlot> = [],
                        active: PrayerPause? = nil, pending: PrayerPause? = nil) -> HomeAction {
        HomeAction.next(state: state, today: today, record: record, current: current, prayed: prayed, active: active, pending: pending)
    }

    func testThePrayerComesFirstThenItsReading() {
        XCTAssertEqual(action(state(), record(2, of: 5), current: .asr), .pause(.asr))
        XCTAssertEqual(action(state(), record(2, of: 5), current: .asr, prayed: [.asr]), .read)
        XCTAssertEqual(action(state(), record(2, of: 5)), .read)
    }

    func testWithoutTheLockReadingLeads() {
        func action(_ state: WirdState, _ record: DayRecord, current: PrayerSlot? = nil, active: PrayerPause? = nil, pending: PrayerPause? = nil) -> HomeAction {
            HomeAction.next(state: state, today: today, record: record, current: current, prayed: [], active: active, pending: pending, pauseLeads: false)
        }
        XCTAssertEqual(action(state(), record(2, of: 5), current: .isha), .read)
        XCTAssertEqual(action(state(), record(5, of: 5), current: .isha), .pause(.isha))
        XCTAssertEqual(action(state(paused: true), record(0, of: 5), current: .isha), .pause(.isha))
        XCTAssertEqual(action(state(finishedPlan: true), record(0, of: 0)), .lightWird)
        XCTAssertEqual(action(state(), record(2, of: 5), current: .isha, active: pause(.isha)), .pauseRunning)
        XCTAssertEqual(action(state(), record(2, of: 5), pending: pause(.asr)), .confirm(.asr))
    }

    func testReadingDoneOrADayOffOffersAPause() {
        XCTAssertEqual(action(state(), record(5, of: 5)), .pause(nil))
        XCTAssertEqual(action(state(paused: true), record(0, of: 5)), .pause(nil))
        XCTAssertEqual(action(state(paused: true), record(0, of: 5), current: .isha), .pause(.isha))
        XCTAssertEqual(action(state(), record(0, of: 0)), .pause(nil))
    }

    func testAFinishedPlanOffersTheLightWirdOnceNothingElseIsDue() {
        let done = state(finishedPlan: true)
        XCTAssertTrue(done.isKhatmahGoalFinished)
        XCTAssertEqual(action(done, record(0, of: 0)), .lightWird)
        XCTAssertEqual(action(done, record(0, of: 0), current: .dhuhr), .pause(.dhuhr))
        XCTAssertEqual(action(done, record(0, of: 0), active: pause(.dhuhr)), .pauseRunning)
        XCTAssertEqual(action(state(finishedPlan: true, paused: true), record(0, of: 0)), .pause(nil))
        // The day it was finished still holds that day's pages.
        XCTAssertEqual(action(done, record(3, of: 20)), .read)
    }

    func testAPauseHoldsTheButtonUntilItIsAnswered() {
        XCTAssertEqual(action(state(), record(0, of: 5), current: .asr, active: pause(.asr)), .pauseRunning)
        XCTAssertEqual(action(state(), record(0, of: 5), current: .maghrib, pending: pause(.asr)), .confirm(.asr))
        XCTAssertEqual(action(state(), record(0, of: 5), active: pause(.maghrib), pending: pause(.asr)), .confirm(.asr))
        XCTAssertEqual(action(state(), record(0, of: 5), pending: pause(nil)), .pauseRunning)
    }

    /// The rule as Home and its day card each spelled it out before: the two must have given this answer.
    func testMatchesWhatHomeDecidedInTwoPlaces() {
        for finishedPlan in [false, true] { for paused in [false, true] { for (read, target) in [(0, 0), (0, 5), (5, 5), (7, 5)] {
            for current in [nil, PrayerSlot.asr] { for prayed in [Set<PrayerSlot>(), [.asr]] {
                for active in [nil, pause(.asr)] { for pending in [nil, pause(nil), pause(.asr)] {
                    let state = state(finishedPlan: finishedPlan, paused: paused), record = record(read, of: target)
                    let pausing = active != nil || pending != nil
                    let slot = current.flatMap { prayed.contains($0) ? nil : $0 }
                    let leads = !pausing && slot == nil && !paused && target == 0 && state.isKhatmahGoalFinished
                    let readNext = !pausing && slot == nil && !paused && target > 0 && !record.isComplete
                    let before: HomeAction = leads ? .lightWird : pending?.slot.map(HomeAction.confirm)
                        ?? (pausing ? .pauseRunning : readNext ? .read : .pause(slot))
                    XCTAssertEqual(action(state, record, current: current, prayed: prayed, active: active, pending: pending), before)
                } }
            } }
        } } }
    }
}
