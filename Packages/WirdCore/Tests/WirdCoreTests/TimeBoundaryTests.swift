import XCTest
@testable import WirdCore

final class TimeBoundaryTests: XCTestCase {
    let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil)

    func testResetStaysOnLocalClockAcrossBothDSTChanges() {
        let tz = TimeZone(identifier: "Pacific/Auckland")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let clock = WirdClock(timeZone: tz, resetMinute: 5 * 60 + 15)
        for day in [DayKey(year: 2027, month: 4, day: 4), DayKey(year: 2027, month: 9, day: 26)] {
            let reset = clock.start(of: day)
            XCTAssertEqual(cal.component(.hour, from: reset), 5)
            XCTAssertEqual(cal.component(.minute, from: reset), 15)
            XCTAssertEqual(clock.day(for: reset), day)
            XCTAssertEqual(clock.day(for: reset.addingTimeInterval(-1)), day.previous)
        }
    }

    func testEidBeforeFajrClosesRamadanOffersButProtectsItsLastReadingDay() throws {
        let tz = riyadh.timeZone
        let eid = DayKey(year: 2027, month: 3, day: 9)
        let early = eid.startDate(in: tz).addingTimeInterval(5 * 60)
        let calendar = HijriCalendar(timeZone: tz)
        var rule = ReadingDayRule(location: riyadh, method: .ummAlQura, hijri: calendar, resetsAtFajr: true)
        let reading = rule.day(at: early)
        XCTAssertEqual(reading, eid.previous)
        XCTAssertEqual(calendar.season(on: eid, beforeFajr: true), .eid(day: 1))
        XCTAssertEqual(calendar.date(for: reading).month, HijriDate.ramadan)
        XCTAssertNil(calendar.ramadanWindow(civil: eid, reading: reading))
        XCTAssertFalse(calendar.canStartShawwal(civil: eid, reading: reading))
        let times = try XCTUnwrap(PrayerCalculator.times(on: eid, at: riyadh, method: .ummAlQura))
        XCTAssertTrue(calendar.canStartShawwal(civil: eid, reading: rule.day(at: times.fajr)))
        rule.resetsAtFajr = false
        XCTAssertTrue(calendar.canStartShawwal(civil: eid, reading: rule.day(at: early)))
        XCTAssertEqual(calendar.ramadanWindow(civil: eid.previous, reading: eid.previous)?.end, eid.previous)
    }

    func testNightKeepsOneRecordThroughMidnightAndChangesAtFajr() throws {
        let evening = DayKey(year: 2027, month: 3, day: 5)
        let tz = riyadh.timeZone
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let late = cal.date(bySettingHour: 23, minute: 50, second: 0, of: evening.startDate(in: tz))!
        let early = cal.date(bySettingHour: 0, minute: 10, second: 0, of: evening.next.startDate(in: tz))!
        let first = try XCTUnwrap(PrayerCalculator.times(on: evening, at: riyadh, method: .ummAlQura))
        let second = try XCTUnwrap(PrayerCalculator.times(on: evening.next, at: riyadh, method: .ummAlQura))
        XCTAssertEqual(first.nightDay(at: late, timeZone: tz), evening)
        XCTAssertEqual(second.nightDay(at: early, timeZone: tz), evening)
        // A midnight reading reset must not split the night checklist.
        XCTAssertEqual(WirdClock(timeZone: tz).day(for: early), evening.next)
        var state = WirdState(goal: .daily(pages: 5))
        state.toggleNightDeed(.qiyam, day: first.nightDay(at: late, timeZone: tz))
        state.toggleNightDeed(.dua, day: second.nightDay(at: early, timeZone: tz))
        XCTAssertEqual(state.days[evening]?.night, [.qiyam, .dua])
        XCTAssertNil(state.days[evening.next])
        XCTAssertEqual(second.nightDay(at: second.fajr.addingTimeInterval(-1), timeZone: tz), evening)
        XCTAssertEqual(second.nightDay(at: second.fajr, timeZone: tz), evening.next)
        let hijri = HijriCalendar(timeZone: tz)
        if case let .ramadan(_, _, night) = hijri.season(on: evening),
           case let .ramadan(_, _, afterMidnight) = hijri.season(on: evening.next, beforeFajr: true),
           case let .ramadan(_, _, afterFajr) = hijri.season(on: evening.next) {
            XCTAssertEqual(night, afterMidnight)
            XCTAssertEqual(afterFajr, night.map { $0 + 1 })
        } else {
            XCTFail("Fixture must be in Ramadan")
        }
    }

    func testCalendarRefreshUsesUpcomingFajrForCountdownAndDawn() throws {
        let day = DayKey(year: 2027, month: 2, day: 20)
        let times = try XCTUnwrap(PrayerCalculator.times(on: day, at: riyadh, method: .ummAlQura))
        let afterMidnight = day.startDate(in: riyadh.timeZone).addingTimeInterval(10 * 60)
        let next = try XCTUnwrap(times.next(after: afterMidnight))
        XCTAssertEqual(next.slot, .fajr)
        XCTAssertLessThan(next.time.timeIntervalSince(afterMidnight), 8 * 3600)
        let dawn = SkyMoment.at(times.fajr.addingTimeInterval(-15 * 60), times: times)
        XCTAssertEqual(dawn.to, .fajr)
        XCTAssertGreaterThan(dawn.mix, 0)
        XCTAssertLessThan(dawn.mix, 1)
    }

    func testReykjavikMaghribAndIshaBothFallAfterMidnight() throws {
        let city = PrayerLocation(latitude: 64.1466, longitude: -21.9426, timeZoneID: "Atlantic/Reykjavik",
                                  countryCode: "IS", cityName: nil)
        let day = DayKey(year: 2027, month: 6, day: 21)
        let previous = try XCTUnwrap(PrayerCalculator.times(on: day.previous, at: city, method: .muslimWorldLeague))
        let times = try XCTUnwrap(PrayerCalculator.times(on: day, at: city, method: .muslimWorldLeague))
        let midnight = day.startDate(in: city.timeZone)
        XCTAssertEqual(previous.maghrib, midnight.addingTimeInterval(4 * 60))
        XCTAssertEqual(previous.isha, midnight.addingTimeInterval(52 * 60))
        XCTAssertEqual(times.next(after: midnight.addingTimeInterval(60), includingPreviousNight: previous)?.time, previous.maghrib)
        XCTAssertEqual(times.next(after: previous.maghrib, includingPreviousNight: previous)?.time, previous.isha)
        XCTAssertEqual(times.next(after: previous.isha, includingPreviousNight: previous)?.time, times.fajr)
    }

    func testPreviousEveningsIshaSurvivesMidnightRefreshInInvercargill() throws {
        let location = PrayerLocation(latitude: -46.4132, longitude: 168.3538, timeZoneID: "Pacific/Auckland", countryCode: "NZ", cityName: nil)
        let day = DayKey(year: 2026, month: 12, day: 15)
        let previous = try XCTUnwrap(PrayerCalculator.times(on: day.previous, at: location, method: .muslimWorldLeague))
        let times = try XCTUnwrap(PrayerCalculator.times(on: day, at: location, method: .muslimWorldLeague))
        let midnight = day.startDate(in: location.timeZone)
        XCTAssertGreaterThan(previous.isha, midnight)
        let next = try XCTUnwrap(times.next(after: midnight, includingPreviousNight: previous))
        XCTAssertEqual(next.slot, .isha)
        XCTAssertEqual(next.time, previous.isha)
        let afterIsha = try XCTUnwrap(times.next(after: previous.isha, includingPreviousNight: previous))
        XCTAssertEqual(afterIsha.slot, .fajr)
        XCTAssertEqual(afterIsha.time, times.fajr)
    }

    func testUnfinishedKhatmahKeepsOriginalPaceAfterEnd() {
        let start = DayKey(year: 2027, month: 2, day: 8)
        let end = start.adding(days: 28)
        let goal = WirdGoal.khatmah(count: 1, start: start, end: end)
        XCTAssertEqual(WirdPlanner.target(for: goal, on: end, pagesReadBefore: 404), 200)
        for day in [end.next, end.adding(days: 10)] {
            XCTAssertEqual(WirdPlanner.target(for: goal, on: day, pagesReadBefore: 404), 21)
            XCTAssertEqual(WirdPlanner.target(for: goal, on: day, pagesReadBefore: 600), 4)
            XCTAssertEqual(WirdPlanner.target(for: goal, on: day, pagesReadBefore: 604), 0)
        }
        let twice = WirdGoal.khatmah(count: 2, start: start, end: end)
        XCTAssertEqual(WirdPlanner.target(for: twice, on: end.next, pagesReadBefore: 404), 42)
    }
}
