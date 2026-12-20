import XCTest
@testable import WirdCore

/// Umm al-Qura dates, Ramadan's window, its nights, and Eid.
final class HijriRamadanTests: XCTestCase {
    let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    var cal: HijriCalendar { HijriCalendar(timeZone: riyadh) }

    func testMonthsAre29Or30AndYearsAre354Or355() {
        for year in 1440...1460 {
            let lengths = (1...12).map { cal.monthLength(year: year, month: $0) }
            XCTAssertTrue(lengths.allSatisfy { $0 == 29 || $0 == 30 }, "\(year): \(lengths)")
            XCTAssertTrue((354...355).contains(lengths.reduce(0, +)), "\(year): \(lengths)")
        }
    }

    func testConsecutiveOverridesCarryOnlyUntilAMonthCanAbsorbTheShift() throws {
        let years = 1440...1460
        let lengths = Dictionary(uniqueKeysWithValues: years.map { ($0, 59 - cal.monthLength(year: $0, month: 9)) })
        let observed = HijriCalendar(adjustment: 1, timeZone: riyadh, ramadanLength: lengths)
        let base = HijriCalendar(adjustment: 1, timeZone: riyadh)

        for year in years {
            var cursor = try XCTUnwrap(base.ramadan(ofHijriYear: year)).start
            var shift = 0
            for offset in 0..<12 {
                let y = offset < 4 ? year : year + 1
                let m = (8 + offset) % 12 + 1
                let computed = base.monthLength(year: y, month: m)
                let length = observed.monthLength(year: y, month: m)
                XCTAssertTrue((29...30).contains(length))
                if offset == 0 {
                    XCTAssertEqual(length, lengths[year])
                } else if (29...30).contains(computed - shift) {
                    XCTAssertEqual(length, computed - shift)
                } else {
                    XCTAssertEqual(length, computed)
                }
                for day in 1...length {
                    let h = HijriDate(year: y, month: m, day: day)
                    XCTAssertEqual(observed.date(for: cursor), h)
                    XCTAssertEqual(observed.day(for: h), cursor)
                    cursor = cursor.next
                }
                XCTAssertNil(observed.day(for: HijriDate(year: y, month: m, day: length + 1)))
                shift += length - computed
            }
            XCTAssertEqual(shift, 0)
            XCTAssertEqual(cursor, base.ramadan(ofHijriYear: year + 1)?.start)
        }
    }

    /// Umm al-Qura's Ramadan, as Saudi Arabia observed it: first day and length.
    func testKnownRamadans() {
        let known: [(year: Int, start: DayKey, length: Int)] = [
            (1444, DayKey(year: 2023, month: 3, day: 23), 29),
            (1445, DayKey(year: 2024, month: 3, day: 11), 30),
            (1446, DayKey(year: 2025, month: 3, day: 1), 29),
            (1447, DayKey(year: 2026, month: 2, day: 18), 30),
            (1448, DayKey(year: 2027, month: 2, day: 8), 29),
        ]
        for k in known {
            let r = cal.ramadan(ofHijriYear: k.year)
            XCTAssertEqual(r?.start, k.start, "\(k.year)")
            XCTAssertEqual(cal.monthLength(year: k.year, month: HijriDate.ramadan), k.length, "\(k.year)")
            XCTAssertEqual(r?.end, k.start.adding(days: k.length - 1), "\(k.year)")
        }
    }

    func testRamadanWindowEdges() throws {
        for year in 1444...1452 {
            let r = try XCTUnwrap(cal.ramadan(ofHijriYear: year))
            let length = r.end.days(since: r.start) + 1
            XCTAssertEqual(cal.date(for: r.start), HijriDate(year: year, month: 9, day: 1))
            XCTAssertEqual(cal.date(for: r.end), HijriDate(year: year, month: 9, day: length))
            XCTAssertEqual(cal.date(for: r.start.previous).month, 8, "\(year): the day before is Sha'ban")
            XCTAssertEqual(cal.date(for: r.end.next), HijriDate(year: year, month: 10, day: 1), "\(year): then Eid")
        }
    }

    func testHijriDayRoundTripsForAWholeYear() throws {
        let first = try XCTUnwrap(cal.day(for: HijriDate(year: 1448, month: 1, day: 1)))
        let next = try XCTUnwrap(cal.day(for: HijriDate(year: 1449, month: 1, day: 1)))
        XCTAssertEqual(next.days(since: first), (1...12).reduce(0) { $0 + cal.monthLength(year: 1448, month: $1) })
        var day = first
        var previous: HijriDate?
        while day < next {
            let h = cal.date(for: day)
            XCTAssertEqual(cal.day(for: h), day)
            if let p = previous {
                // Each day is the next Hijri day: +1, or day 1 of the next month.
                XCTAssertTrue((h.month == p.month && h.day == p.day + 1) || (h.month == p.month + 1 && h.day == 1), "\(p) -> \(h)")
            }
            previous = h
            day = day.next
        }
    }

    func testAdjustmentShiftsTheWholeMonth() throws {
        let base = try XCTUnwrap(cal.ramadan(ofHijriYear: 1448))
        let late = try XCTUnwrap(HijriCalendar(adjustment: -1, timeZone: riyadh).ramadan(ofHijriYear: 1448))
        let early = try XCTUnwrap(HijriCalendar(adjustment: 1, timeZone: riyadh).ramadan(ofHijriYear: 1448))
        XCTAssertEqual(late.start, base.start.next)
        XCTAssertEqual(late.end, base.end.next)
        XCTAssertEqual(early.start, base.start.previous)
        // Out-of-range adjustments are clamped to two days.
        XCTAssertEqual(HijriCalendar(adjustment: 9, timeZone: riyadh).adjustment, 2)
        XCTAssertEqual(HijriCalendar(adjustment: -9, timeZone: riyadh).adjustment, -2)
        let lateCal = HijriCalendar(adjustment: -1, timeZone: riyadh)
        XCTAssertEqual(lateCal.season(on: base.start).isRamadan, false)
        XCTAssertEqual(lateCal.season(on: base.start.next), .ramadan(day: 1, length: 29, tonight: 2))
    }

    // MARK: Nights

    /// Night N falls before day N: in the daytime "tonight" is the coming night, before Fajr it is
    /// the night still going on, which began the evening before.
    func testTheNightBelongsToTheNextDay() throws {
        for year in [1447, 1448] {
            let r = try XCTUnwrap(cal.ramadan(ofHijriYear: year))
            let length = r.end.days(since: r.start) + 1
            for n in 0..<length {
                let day = r.start.adding(days: n)
                guard case let .ramadan(d, len, tonight) = cal.season(on: day),
                      case let .ramadan(dBefore, _, ongoing) = cal.season(on: day, beforeFajr: true) else {
                    return XCTFail("\(year) day \(n + 1) is not Ramadan")
                }
                XCTAssertEqual(d, n + 1); XCTAssertEqual(dBefore, n + 1); XCTAssertEqual(len, length)
                XCTAssertEqual(ongoing, n + 1, "before Fajr on day \(n + 1) it's still night \(n + 1)")
                XCTAssertEqual(tonight, n + 1 < length ? n + 2 : nil, "\(year) day \(n + 1)")
                // After midnight it's the same night as the evening before.
                if n > 0, case let .ramadan(_, _, lastEvening) = cal.season(on: day.previous) {
                    XCTAssertEqual(ongoing, lastEvening)
                }
            }
            // The last evening of Ramadan is Eid night, and it is still Eid night before Fajr.
            XCTAssertEqual(cal.season(on: r.end.next, beforeFajr: true), .eid(day: 1))
        }
    }

    func testLastTenAndOddNights() throws {
        for (year, length) in [(1447, 30), (1448, 29)] {
            let r = try XCTUnwrap(cal.ramadan(ofHijriYear: year))
            var lastTen: [Int] = [], odd: [Int] = []
            for n in 0..<length {
                for beforeFajr in [false, true] {
                    let s = cal.season(on: r.start.adding(days: n), beforeFajr: beforeFajr)
                    guard case let .ramadan(_, _, tonight) = s else { return XCTFail() }
                    if s.isLastTenNights, let t = tonight { lastTen.append(t) }
                    if s.isOddLastTenNight, let t = tonight { odd.append(t) }
                    XCTAssertEqual(s.isLastTenNights, (tonight ?? 0) >= 21)
                }
            }
            XCTAssertEqual(Set(lastTen), Set(21...length), "\(year)")
            XCTAssertEqual(Set(odd), [21, 23, 25, 27, 29], "\(year)")
            // The 20th's daytime already looks ahead to the 21st night; before Fajr on the 21st it's still on.
            XCTAssertTrue(cal.season(on: r.start.adding(days: 19)).isOddLastTenNight)
            XCTAssertFalse(cal.season(on: r.start.adding(days: 19), beforeFajr: true).isLastTenNights)
            XCTAssertTrue(cal.season(on: r.start.adding(days: 20), beforeFajr: true).isOddLastTenNight)
            XCTAssertFalse(cal.season(on: r.start.adding(days: 20)).isOddLastTenNight)   // tonight is the 22nd
            // Eid night is not one of the nights.
            XCTAssertFalse(cal.season(on: r.end).isLastTenNights)
        }
        XCTAssertFalse(Season.regular.isLastTenNights)
        XCTAssertFalse(Season.eid(day: 1).isOddLastTenNight)
    }

    // MARK: Seasons around Ramadan

    func testSeasonsAroundRamadan() throws {
        let r = try XCTUnwrap(cal.ramadan(ofHijriYear: 1448))
        XCTAssertEqual(cal.season(on: r.start.adding(days: -31)), .regular)
        XCTAssertEqual(cal.season(on: r.start.adding(days: -30)), .preRamadan(daysLeft: 30))
        XCTAssertEqual(cal.season(on: r.start.previous), .preRamadan(daysLeft: 1))
        XCTAssertEqual(cal.season(on: r.start), .ramadan(day: 1, length: 29, tonight: 2))
        XCTAssertTrue(cal.season(on: r.start).isRamadan)
        XCTAssertEqual(cal.season(on: r.end), .ramadan(day: 29, length: 29, tonight: nil))
        XCTAssertEqual(cal.season(on: r.end.adding(days: 1)), .eid(day: 1))
        XCTAssertEqual(cal.season(on: r.end.adding(days: 3)), .eid(day: 3))
        XCTAssertEqual(cal.season(on: r.end.adding(days: 4)), .shawwal(day: 4))
        let shawwalLength = cal.monthLength(year: 1448, month: HijriDate.shawwal)
        XCTAssertEqual(cal.season(on: r.end.adding(days: shawwalLength)), .shawwal(day: shawwalLength))
        XCTAssertEqual(cal.season(on: r.end.adding(days: shawwalLength + 1)), .regular)   // Dhu al-Qa'dah
        XCTAssertFalse(cal.season(on: r.end.adding(days: 1)).isRamadan)
    }

    func testCurrentOrNextRamadan() throws {
        let this = try XCTUnwrap(cal.ramadan(ofHijriYear: 1448))
        let next = try XCTUnwrap(cal.ramadan(ofHijriYear: 1449))
        XCTAssertEqual(cal.currentOrNextRamadan(from: this.start.adding(days: -100))?.start, this.start)
        XCTAssertEqual(cal.currentOrNextRamadan(from: this.start)?.start, this.start)
        XCTAssertEqual(cal.currentOrNextRamadan(from: this.end)?.start, this.start)
        XCTAssertEqual(cal.currentOrNextRamadan(from: this.end.next)?.start, next.start)
        // Dhu al-Hijjah of 1448 looks ahead to Ramadan 1449.
        let dhulHijjah = try XCTUnwrap(cal.day(for: HijriDate(year: 1448, month: HijriDate.dhulHijjah, day: 10)))
        XCTAssertEqual(cal.currentOrNextRamadan(from: dhulHijjah)?.start, next.start)
    }
}
