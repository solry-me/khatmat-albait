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

    /// This Hijri month, as the year holds it.
    private func thisMonth(_ s: WirdState) -> Insights.Month {
        let now = hijri.date(for: today).month
        return Insights.year(of: s, today: today, hijri: hijri).first { $0.month == now }!
    }

    func testTheExpectedFinishIsThePlansUntilThereIsAPace() {
        let end = today.adding(days: 17)
        XCTAssertEqual(Insights.expectedFinish(of: state([:]), scheduled: .khatmah(count: 1, start: today, end: end), today: today), end)
        XCTAssertEqual(Insights.expectedFinish(of: state([:]), scheduled: nil, today: today), today.adding(days: 121), "604 pages, five a day")
        let read = state([2: 10, 1: 10, 0: 10], goal: 10)
        XCTAssertEqual(Insights.expectedFinish(of: read, scheduled: nil, today: today), Insights.finish(of: read, today: today))
    }

    func testDaysTheAppStayedClosedAreMissed() {
        // Read ten and nine days ago, and today; nothing recorded between.
        let m = thisMonth(state([10: 5, 9: 5, 0: 5]))
        XCTAssertEqual(m.days[0], .none, "before the record")
        XCTAssertEqual(m.days[2], .lit)
        XCTAssertEqual(m.days[3], .missed)
        XCTAssertEqual(m.days.filter { $0 == .missed }.count, 8)
        XCTAssertEqual(m.lit, 3)
        XCTAssertEqual(m.part, 3 / Double(m.days.count), accuracy: 0.001)
    }

    func testAPausedTodayIsPausedAtOnce() {
        var s = state([1: 5])
        XCTAssertEqual(thisMonth(s).days[11], .ahead)
        s.pausedDays.insert(today)
        XCTAssertEqual(thisMonth(s).days[11], .paused)
    }
}
