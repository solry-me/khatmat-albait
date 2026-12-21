import XCTest
@testable import WirdCore

final class EidMoonTests: XCTestCase {
    private let zone = PrayerLocation.makkah.timeZone

    func testAddingNightAndDay30() throws {
        let base = HijriCalendar(timeZone: zone)
        let observed = HijriCalendar(timeZone: zone, ramadanLength: [1448: 30])
        let window = try XCTUnwrap(base.ramadan(ofHijriYear: 1448))
        let last = window.end.next
        let moved = try XCTUnwrap(observed.ramadanWindow(civil: window.start, reading: window.start))
        XCTAssertEqual(moved.start, window.start)
        XCTAssertEqual(moved.end, last)
        XCTAssertEqual(observed.season(on: window.end), .ramadan(day: 29, length: 30, tonight: 30))
        XCTAssertTrue(observed.season(on: window.end).isLastTenNights)
        XCTAssertEqual(observed.season(on: last, beforeFajr: true), .ramadan(day: 30, length: 30, tonight: 30))
        XCTAssertEqual(observed.season(on: last), .ramadan(day: 30, length: 30, tonight: nil))
        XCTAssertEqual(observed.date(for: last), HijriDate(year: 1448, month: 9, day: 30))
        XCTAssertEqual(observed.season(on: last.next), .eid(day: 1))
        XCTAssertEqual(observed.date(for: last.next), HijriDate(year: 1448, month: 10, day: 1))
        XCTAssertNil(observed.ramadanWindow(civil: last.next, reading: last))
    }

    func testRemovingNightAndDay30() throws {
        let base = HijriCalendar(timeZone: zone)
        let observed = HijriCalendar(timeZone: zone, ramadanLength: [1447: 29])
        let window = try XCTUnwrap(base.ramadan(ofHijriYear: 1447))
        let last = window.end.previous
        let moved = try XCTUnwrap(observed.ramadanWindow(civil: window.start, reading: window.start))
        XCTAssertEqual(moved.start, window.start)
        XCTAssertEqual(moved.end, last)
        XCTAssertEqual(observed.season(on: last, beforeFajr: true), .ramadan(day: 29, length: 29, tonight: 29))
        XCTAssertEqual(observed.season(on: last), .ramadan(day: 29, length: 29, tonight: nil))
        XCTAssertFalse(observed.season(on: last).isLastTenNights)
        XCTAssertEqual(observed.date(for: last), HijriDate(year: 1447, month: 9, day: 29))
        XCTAssertNil(observed.day(for: HijriDate(year: 1447, month: 9, day: 30)))
        XCTAssertEqual(observed.season(on: window.end, beforeFajr: true), .eid(day: 1))
        XCTAssertEqual(observed.season(on: window.end), .eid(day: 1))
        XCTAssertEqual(observed.date(for: window.end), HijriDate(year: 1447, month: 10, day: 1))
        XCTAssertNil(observed.ramadanWindow(civil: window.end, reading: last))
    }

    func testShortenedRamadanDoesNotOffer31Shawwal() throws {
        let observed = HijriCalendar(timeZone: zone, ramadanLength: [1451: 29])
        let window = try XCTUnwrap(observed.ramadan(ofHijriYear: 1451))
        let goal = observed.ramadanGoal(count: 1, window: window)
        let light = try XCTUnwrap(WirdPlanner.lighterFinish(for: goal, on: window.end.next, pagesReadBefore: 449, hijri: observed))
        XCTAssertEqual(light.end, DayKey(year: 2030, month: 3, day: 5))
        // The stored goal also works with the default calendar, which still calls Eid Ramadan 30.
        XCTAssertEqual(WirdPlanner.lighterFinish(for: goal, on: window.end.next, pagesReadBefore: 449)?.end, light.end)
        XCTAssertEqual(observed.monthLength(year: 1451, month: 10), 30)
        XCTAssertNil(observed.day(for: HijriDate(year: 1451, month: 10, day: 31)))
        let first = HijriDate(year: 1451, month: 11, day: 1)
        XCTAssertEqual(observed.date(for: light.end), first)
        XCTAssertEqual(observed.day(for: first), light.end)
    }

    func testBothMonthsRoundTripAndRejoinAtDhulQadahWhenPossibleWithAdjustment() throws {
        for shift in [-2, 0, 1] {
            let base = HijriCalendar(adjustment: shift, timeZone: zone)
            for year in 1440...1460 {
                let r = try XCTUnwrap(base.ramadan(ofHijriYear: year))
                let length = base.monthLength(year: year, month: 9) == 29 ? 30 : 29
                let observed = HijriCalendar(adjustment: shift, timeZone: zone, ramadanLength: [year: length])
                let computedNext = try XCTUnwrap(base.day(for: HijriDate(year: year, month: 11, day: 1)))
                // Keep the original boundary whenever Shawwal can absorb the change.
                let shawwal = min(30, max(29, computedNext.days(since: r.start) - length))
                let next = r.start.adding(days: length + shawwal)
                XCTAssertEqual(observed.date(for: r.start.previous), base.date(for: r.start.previous))
                XCTAssertEqual(observed.monthLength(year: year, month: 9), length)
                XCTAssertEqual(observed.monthLength(year: year, month: 10), next.days(since: r.start) - length)
                for n in 0..<next.days(since: r.start) {
                    let day = r.start.adding(days: n)
                    let h = n < length ? HijriDate(year: year, month: 9, day: n + 1)
                                       : HijriDate(year: year, month: 10, day: n - length + 1)
                    XCTAssertEqual(observed.date(for: day), h)
                    XCTAssertEqual(observed.day(for: h), day)
                }
                XCTAssertEqual(observed.date(for: next), HijriDate(year: year, month: 11, day: 1))
                XCTAssertEqual(observed.date(for: next.next), HijriDate(year: year, month: 11, day: 2))
                XCTAssertEqual(observed.ramadan(ofHijriYear: year + 1)?.end, base.ramadan(ofHijriYear: year + 1)?.end)
            }
        }
    }

    func testLiveAndScheduledRamadanGoalsMoveAndUndoWithoutLosingPages() throws {
        let old = HijriCalendar(timeZone: zone)
        let new = HijriCalendar(timeZone: zone, ramadanLength: [1447: 29, 1448: 30])
        for year in [1447, 1448] {
            let original = try XCTUnwrap(old.ramadan(ofHijriYear: year))
            let moved = try XCTUnwrap(new.ramadan(ofHijriYear: year))
            let today = original.start.adding(days: 28)
            let goal = old.ramadanGoal(count: 1, window: original)
            let expected = WirdGoal.khatmah(count: 1, start: original.start, end: moved.end,
                                            deadline: .ramadan(year: year, extraDays: 0))
            XCTAssertNotEqual(moved.end, original.end)
            XCTAssertEqual(goal.adjustedRamadan(from: old, to: new, pending: true), expected)
            var state = WirdState(goal: goal)
            state.markRead(page: 1, day: original.start)
            state.markRead(page: 2, day: today)
            state.adjustRamadan(from: old, to: new, today: today)
            XCTAssertEqual(state.goal, expected)
            XCTAssertEqual(state.days[today]?.target, year == 1448 ? 302 : 603)
            XCTAssertEqual(state.goalPagesCovered, 2)
            XCTAssertEqual(state.days[original.start]?.pages, [1])
            XCTAssertEqual(state.days[today]?.pages, [2])
            state.adjustRamadan(from: new, to: old, today: today)
            XCTAssertEqual(state.goal, goal)
            XCTAssertEqual(state.goalPagesCovered, 2)
        }
    }

    func testSettingsWithoutObservationsAndRoundTrip() throws {
        let json = """
        {"onboardingDone":true,"displayName":"A","hanafiAsr":false,"hijriAdjustment":-1,
         "prayerReminders":false,"splitAfterPrayers":true,"resetRule":"afterFajr",
         "readerFontSize":25,"readerTheme":"auto","nightReminderMinute":150,
         "lockEnabled":false,"emergencyUnlocksUsed":{},"cantAffordGranted":false}
        """
        var settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertNil(settings.ramadanLength)
        XCTAssertEqual(settings.hijriAdjustment, -1)
        settings.ramadanLength = [1447: 29, 1448: 30]
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings)), settings)
    }

    // The lock's Eid days (r34 #4): three days once sighted, and before that every day Eid could
    // be, so neither a 29- nor a 30-day Ramadan locks a phone on any of Eid's three days.
    func testEidDaysCoverBothSightings() throws {
        for year in 1447...1452 {
            let base = HijriCalendar(timeZone: zone)
            let unsighted = try XCTUnwrap(base.eidDays(year: year, sighted: false))
            XCTAssertEqual(unsighted.upperBound.days(since: unsighted.lowerBound), 3)
            for length in [29, 30] {
                let cal = HijriCalendar(timeZone: zone, ramadanLength: [year: length])
                let sighted = try XCTUnwrap(cal.eidDays(year: year, sighted: true))
                XCTAssertEqual(sighted.upperBound.days(since: sighted.lowerBound), 2)
                XCTAssertEqual(cal.date(for: sighted.lowerBound), HijriDate(year: year, month: HijriDate.shawwal, day: 1))
                XCTAssertEqual(cal.date(for: sighted.upperBound), HijriDate(year: year, month: HijriDate.shawwal, day: 3))
                XCTAssertTrue(unsighted.contains(sighted.lowerBound) && unsighted.contains(sighted.upperBound),
                              "\(year), \(length) days: Eid falls outside the unsighted days")
                let lastOfRamadan = try XCTUnwrap(cal.ramadan(ofHijriYear: year)).end
                XCTAssertFalse(sighted.contains(lastOfRamadan))
            }
        }
    }

    func testEidYearTurnsAfterShawwal() throws {
        let cal = HijriCalendar(timeZone: zone)
        let r = try XCTUnwrap(cal.ramadan(ofHijriYear: 1448))
        XCTAssertEqual(cal.eidYear(on: r.start), 1448)
        XCTAssertEqual(cal.eidYear(on: r.end.adding(days: 20)), 1448)      // Shawwal
        XCTAssertEqual(cal.eidYear(on: r.end.adding(days: 45)), 1449)      // Dhu al-Qa'dah
    }
}
