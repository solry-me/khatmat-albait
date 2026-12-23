import XCTest
@testable import WirdCore

final class InsightsTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Riyadh")!
    private var hijri: HijriCalendar { HijriCalendar(timeZone: tz) }
    private let today = DayKey(year: 2027, month: 2, day: 19)       // 12 Ramadan 1448

    /// `read[k]`: pages read k days ago, out of a goal of five.
    private func state(_ read: [Int: Int], goal: Int = 5) -> WirdState {
        var s = WirdState(goal: .daily(pages: goal))
        var page = 1
        for back in read.keys.sorted(by: >) {
            let day = today.adding(days: -back)
            for _ in 0..<read[back]! {
                _ = s.markRead(page: page, day: day, at: day.startDate(in: tz))
                page += 1
            }
            if read[back] == 0 { s.record(for: day) }
        }
        return s
    }

    func testTheYearStartsWhereReadingDid() {
        let s = state([20: 5, 19: 5, 0: 5])
        let year = Insights.year(of: s, today: today, hijri: hijri)
        XCTAssertEqual(year.count, 12)
        XCTAssertEqual(year[0].month, 8, "Shaban, when it began")
        XCTAssertEqual(year[1].month, 9)
        XCTAssertEqual(year[1].days[11], .lit, "today, 12 Ramadan")
        XCTAssertEqual(year[1].days[12], .ahead)
        XCTAssertEqual(year.map(\.lit).reduce(0, +), 3)
        XCTAssertTrue(year.allSatisfy { (29...30).contains($0.days.count) })
        XCTAssertTrue(year[11].days.allSatisfy { $0 == .ahead })
    }

    func testAnOldRecordShowsTheLastTwelveMonths() {
        let year = Insights.year(of: state([700: 5, 0: 5]), today: today, hijri: hijri)
        XCTAssertEqual(year.last?.month, 9)
        XCTAssertEqual(year.first?.month, 10)
        XCTAssertEqual(year.first?.year, 1447)
    }

    func testPaceNeedsThreeDaysAndCountsTheEmptyOnes() {
        XCTAssertNil(Insights.pace(of: state([:]), today: today))
        XCTAssertNil(Insights.pace(of: state([3: 5, 1: 5]), today: today))
        // 5, nothing, 5, 5, then today still open: 15 pages over four days.
        XCTAssertEqual(Insights.pace(of: state([4: 5, 2: 5, 1: 5]), today: today)!, 3.75, accuracy: 0.001)
        // Today done counts too.
        XCTAssertEqual(Insights.pace(of: state([2: 5, 1: 5, 0: 5]), today: today)!, 5, accuracy: 0.001)
    }

    func testTheFinishFollowsThePace() {
        let s = state([2: 10, 1: 10, 0: 10], goal: 10)
        XCTAssertEqual(Insights.finish(of: s, today: today), today.adding(days: 58))       // 574 pages at ten a day
        XCTAssertNil(Insights.finish(of: state([1: 5]), today: today))
    }

    func testWeekdaysAndWeeks() {
        let s = state([14: 5, 7: 2, 1: 5, 0: 5])
        let days = Insights.weekdays(of: s, today: today)
        XCTAssertEqual(days[today.weekday].done, 2)
        XCTAssertEqual(days[today.weekday].of, 3)
        XCTAssertEqual(days[today.previous.weekday].done, 1)
        XCTAssertEqual(Insights.weeks(3, of: s, today: today), [5, 2, 10])
    }

    func testTheRunThatWasLost() {
        XCTAssertEqual(Insights.lostRun(of: state([4: 5, 3: 5, 2: 5, 1: 0]), today: today), 3)
        XCTAssertNil(Insights.lostRun(of: state([3: 5, 2: 5, 1: 5]), today: today), "still going until today ends")
        XCTAssertNil(Insights.lostRun(of: state([3: 5, 2: 0, 1: 0]), today: today), "one day isn't a run")
        XCTAssertNil(Insights.lostRun(of: state([12: 5, 11: 5, 10: 5, 9: 0, 1: 0]), today: today), "long gone")
        XCTAssertNil(Insights.lostRun(of: state([4: 5, 3: 5, 2: 0, 0: 5]), today: today), "a new one has begun")
    }

    // MARK: The month's door

    private func month(_ lit: Int, missed: Int = 0, paused: Int = 0, before: Int = 0, ahead: Int = 0) -> Insights.Month {
        Insights.Month(year: 1448, month: 9, days: Array(repeating: .none, count: before) + Array(repeating: .lit, count: lit)
                       + Array(repeating: .missed, count: missed) + Array(repeating: .paused, count: paused) + Array(repeating: .ahead, count: ahead))
    }

    func testFiveDaysInSixOpenTheDoor() {
        XCTAssertEqual(month(0, ahead: 30).needed, 25)
        XCTAssertEqual(month(0, ahead: 29).needed, 25)
        XCTAssertFalse(month(24, missed: 5).isOpen)
        XCTAssertTrue(month(25, missed: 4).isOpen)
        XCTAssertEqual(month(12, ahead: 17).left, 13)
        XCTAssertTrue(month(12, missed: 3, ahead: 14).canOpen)
        XCTAssertFalse(month(5, missed: 10, ahead: 14).canOpen)
    }

    func testAMonthBegunLateOrPausedAsksOnlyForItsOwnDays() {
        XCTAssertEqual(month(3, before: 19, ahead: 8).needed, 10)
        XCTAssertEqual(month(10, missed: 0, paused: 8, ahead: 11).needed, 18, "eight paused days leave twenty-one")
        XCTAssertFalse(month(0, before: 30).isOpen, "a month before the record has no door to open")
        XCTAssertFalse(month(0, before: 30).begun)
    }

    func testDaysTheAppStayedClosedAreMissed() {
        // Read ten and nine days ago, and today; nothing recorded between.
        let m = Insights.month(of: state([10: 5, 9: 5, 0: 5]), today: today, hijri: hijri)
        XCTAssertEqual(m.days[0], .none, "before the record")
        XCTAssertEqual(m.days[2], .lit)
        XCTAssertEqual(m.days[3], .missed)
        XCTAssertEqual(m.days.filter { $0 == .missed }.count, 8)
        XCTAssertEqual(m.counted, m.days.count - 1)
    }

    func testPausingTodayAsksForADayLessAtOnce() {
        var s = state([1: 5])
        let before = Insights.month(of: s, today: today, hijri: hijri).counted
        s.pausedDays.insert(today)
        let after = Insights.month(of: s, today: today, hijri: hijri)
        XCTAssertEqual(after.counted, before - 1)
        XCTAssertEqual(after.days[11], .paused)
    }

    func testThisMonth() {
        let m = Insights.month(of: state([1: 5, 0: 5]), today: today, hijri: hijri)
        XCTAssertEqual(m.month, 9)
        XCTAssertEqual(m.lit, 2)
        XCTAssertEqual(m.days[9], .none, "10 Ramadan, before the record")
        XCTAssertEqual(m.days[12], .ahead)
        XCTAssertEqual(m, Insights.year(of: state([1: 5, 0: 5]), today: today, hijri: hijri).first)
    }
}
