import XCTest
@testable import WirdCore

/// What Home, the lock and the last ten nights ask of one instant: which reading day it is, whether it is
/// night, whether Eid keeps the lock off, and what each prayer's tile says.
final class DayRulesTests: XCTestCase {
    private let riyadh = PrayerLocation(latitude: 24.71, longitude: 46.68, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil)
    private let tromso = PrayerLocation(latitude: 69.65, longitude: 18.96, timeZoneID: "Europe/Oslo", countryCode: "NO", cityName: nil)
    private let day = DayKey(year: 2027, month: 2, day: 19)

    private func at(_ day: DayKey, _ hour: Int, _ minute: Int = 0, in place: PrayerLocation? = nil) -> Date {
        WirdClock(timeZone: (place ?? riyadh).timeZone, resetMinute: hour * 60 + minute).start(of: day)
    }
    private func times(_ day: DayKey) throws -> PrayerTimesDay {
        try XCTUnwrap(PrayerCalculator.times(on: day, at: riyadh, method: .ummAlQura))
    }

    // MARK: The reading clock

    func testTheClockTurnsAtFajrAndAgreesWithTheRemindersRule() throws {
        let rule = ReadingDayRule(location: riyadh, method: .ummAlQura, hijri: HijriCalendar(timeZone: riyadh.timeZone), resetsAtFajr: true)
        for offset in stride(from: 0, to: 360, by: 30) {
            let d = day.adding(days: offset), fajr = try times(d).fajr
            for (instant, expected) in [(fajr.addingTimeInterval(-60), d.previous), (fajr, d), (at(d, 12), d), (at(d, 0, 5), d.previous)] {
                let clock = WirdClock(at: instant, location: riyadh, method: .ummAlQura, hijri: HijriCalendar(timeZone: riyadh.timeZone), resetsAtFajr: true)
                XCTAssertEqual(clock.day(for: instant), expected)
                XCTAssertEqual(rule.day(at: instant), expected)
            }
        }
    }

    /// London's table has its own Fajr in Ramadan. The day turned five minutes after it, and the widget said yesterday's
    /// reading was done until the next full hour.
    func testTheDayTurnsAtTheFajrThatIsShown() throws {
        let london = PrayerLocation(latitude: 51.5074, longitude: -0.1278, timeZoneID: "Europe/London", countryCode: "GB", cityName: nil)
        let hijri = HijriCalendar(timeZone: london.timeZone), method = london.automaticMethod
        let rule = ReadingDayRule(location: london, method: method, hijri: hijri, resetsAtFajr: true)
        for offset in 0..<40 {                                      // Ramadan 1448 and the days either side
            let d = DayKey(year: 2027, month: 2, day: 4).adding(days: offset)
            let fajr = try XCTUnwrap(PrayerCalculator.times(on: d, at: london, method: method, inRamadan: hijri.isRamadan(d))).fajr
            for (instant, expected) in [(fajr.addingTimeInterval(-60), d.previous), (fajr, d)] {
                XCTAssertEqual(rule.day(at: instant), expected, "\(d)")
                XCTAssertEqual(WirdClock(at: instant, location: london, method: method, hijri: hijri, resetsAtFajr: true).day(for: instant), expected, "\(d)")
            }
        }
    }

    func testTheClockTurnsAtMidnightWhenAsked() {
        let clock = WirdClock(at: at(day, 1), location: riyadh, method: .ummAlQura, hijri: HijriCalendar(timeZone: riyadh.timeZone), resetsAtFajr: false)
        XCTAssertEqual(clock.resetMinute, 0)
        XCTAssertEqual(clock.day(for: at(day, 0, 1)), day)
        XCTAssertEqual(clock.timeZone, riyadh.timeZone)
    }

    func testWithoutAFajrTheClockTurnsAtFour() {
        let june = DayKey(year: 2027, month: 6, day: 21)
        XCTAssertNil(PrayerCalculator.times(on: june, at: tromso, method: .muslimWorldLeague))
        let clock = WirdClock(at: at(june, 12, in: tromso), location: tromso, method: .muslimWorldLeague, hijri: HijriCalendar(timeZone: tromso.timeZone), resetsAtFajr: true)
        XCTAssertEqual(clock.resetMinute, 4 * 60)
    }

    // MARK: Night

    func testNightRunsFromMaghribToFajr() throws {
        let t = try times(day), zone = riyadh.timeZone
        func night(_ date: Date) -> Bool { PrayerTimesDay.isNight(at: date, times: t, timeZone: zone) }
        XCTAssertFalse(night(t.maghrib.addingTimeInterval(-1)))
        XCTAssertTrue(night(t.maghrib))
        XCTAssertTrue(night(t.isha))
        XCTAssertTrue(night(t.fajr.addingTimeInterval(-1)))
        for date in [t.fajr, t.sunrise, t.dhuhr, t.asr] { XCTAssertFalse(night(date)) }
    }

    func testNightWithoutPrayerTimesIsAnEveningWindow() {
        let zone = tromso.timeZone
        for (hour, expected) in [(4, true), (5, false), (12, false), (17, false), (18, true), (23, true)] {
            XCTAssertEqual(PrayerTimesDay.isNight(at: at(day, hour, in: tromso), times: nil, timeZone: zone), expected, "\(hour):00")
        }
    }

    // MARK: Eid

    func testEidKeepsTheLockOffFromResetToReset() throws {
        let clock = WirdClock(timeZone: riyadh.timeZone, resetMinute: 5 * 60)
        for year in 1447...1450 {
            let plain = HijriCalendar(timeZone: riyadh.timeZone)
            let ramadan = try XCTUnwrap(plain.ramadan(ofHijriYear: year))
            let mid = ramadan.start.adding(days: 9)
            // Nobody has said yet: every day Eid could be.
            let open = try XCTUnwrap(plain.eidQuiet(civil: mid, reading: mid, clock: clock).first)
            XCTAssertEqual(open.start, clock.start(of: ramadan.start.adding(days: 29)))
            XCTAssertEqual(open.end, clock.start(of: ramadan.start.adding(days: 33)))
            // The sighting chosen: its own three days, even while it is still Ramadan.
            for length in [29, 30] {
                let sighted = HijriCalendar(timeZone: riyadh.timeZone, ramadanLength: [year: length])
                let quiet = try XCTUnwrap(sighted.eidQuiet(civil: mid, reading: mid, clock: clock).first)
                XCTAssertEqual(quiet.start, clock.start(of: ramadan.start.adding(days: length)))
                XCTAssertEqual(quiet.duration, 3 * 86_400)
            }
        }
    }

    func testEidIsKnownOnceTheTwentyNinthHasPassed() throws {
        let clock = WirdClock(timeZone: riyadh.timeZone, resetMinute: 5 * 60)
        let hijri = HijriCalendar(timeZone: riyadh.timeZone)
        let ramadan = try XCTUnwrap(hijri.ramadan(ofHijriYear: 1448))
        let after = ramadan.start.adding(days: 29)
        // Before Fajr the reading day is still the 29th: not known yet.
        XCTAssertEqual(try XCTUnwrap(hijri.eidQuiet(civil: after, reading: after.previous, clock: clock).first).duration, 4 * 86_400)
        let quiet = try XCTUnwrap(hijri.eidQuiet(civil: after, reading: after, clock: clock).first)
        XCTAssertEqual(quiet.start, clock.start(of: ramadan.end.next))
        XCTAssertEqual(quiet.duration, 3 * 86_400)
    }

    // MARK: The prayers' tiles

    private func options(_ slots: Set<PrayerSlot> = Set(PrayerSlot.obligatory)) -> ReminderOptions {
        ReminderOptions(location: riyadh, method: .ummAlQura, hanafiAsr: false, prayerReminders: true,
                        splitAfterPrayers: true, readingSlots: slots, scheduledGoal: nil, resetsAtFajr: true)
    }

    func testTheRowAlwaysAddsUpToWhatIsLeft() throws {
        let t = try times(day), next = try times(day.next).fajr
        for read in [0, 4, 9, 20] {
            for now in [t.fajr, t.sunrise, t.dhuhr, t.asr, t.maghrib, t.isha].map({ $0.addingTimeInterval(60) }) {
                let row = ReminderPlanner.livePrayerSplit(target: 21, remaining: 21 - read, options: options(), day: day,
                                                          times: t, nextFajr: next, now: now, prayed: [])
                XCTAssertEqual(row.reduce(0, +), 21 - read)
                for (slot, pages) in zip(PrayerSlot.obligatory, row) where slot != t.current(at: now) && t.time(slot)! <= now {
                    XCTAssertEqual(pages, 0, "\(slot) is past")
                }
            }
        }
    }

    func testThePrayerOfNowKeepsItsPagesAfterItIsTicked() throws {
        let t = try times(day), next = try times(day.next).fajr
        let row = ReminderPlanner.livePrayerSplit(target: 20, remaining: 12, options: options(), day: day, times: t,
                                                  nextFajr: next, now: t.asr.addingTimeInterval(60), prayed: [.fajr, .dhuhr, .asr])
        XCTAssertEqual(row, [0, 0, 4, 4, 4])
    }

    // MARK: The lit house

    func testWindowsLightInThirds() {
        func lit(_ pages: Int, of target: Int) -> Int? {
            var record = DayRecord(target: target)
            record.pages = Array(1..<(pages + 1))
            return record.litWindows
        }
        XCTAssertNil(lit(3, of: 0))
        XCTAssertEqual([0, 6, 7, 13, 14, 20, 21, 30].map { lit($0, of: 21) }, [0, 0, 1, 1, 2, 2, 3, 3])
    }

    func testAFinishedDayStaysLitWhenItsTargetGrows() {
        var record = DayRecord(target: 20)
        record.pages = [1, 2]
        record.completedAt = at(day, 12)
        XCTAssertEqual(record.litWindows, DayRecord.windows)
    }
}
