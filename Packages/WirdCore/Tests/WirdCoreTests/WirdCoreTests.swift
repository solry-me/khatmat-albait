import XCTest
@testable import WirdCore

final class QuranTests: XCTestCase {
    let q = Quran.shared

    func testStructure() {
        XCTAssertEqual(q.suras.count, 114)
        XCTAssertEqual(q.sura(2).name, "البقرة")
        // Names as the printed index spells them, not Tanzil's loose spellings (build_quran_meta.py).
        XCTAssertEqual(q.sura(14).name, "إبراهيم")
        XCTAssertEqual(q.sura(34).name, "سبأ")
        XCTAssertEqual(q.sura(84).name, "الانشقاق")
        XCTAssertEqual(q.verses(onPage: 1).count, 7)
        XCTAssertEqual(q.verses(onPage: 1).first, VerseRef(1, 1))
        XCTAssertEqual(q.firstVerse(onPage: 2), VerseRef(2, 1))
        XCTAssertEqual(q.verses(onPage: 604).last, VerseRef(114, 6))
        // Every verse is on exactly one page.
        let total = (1...Quran.pageCount).reduce(0) { $0 + q.verses(onPage: $1).count }
        XCTAssertEqual(total, Quran.verseCount)
    }

    func testRefRoundTrip() {
        for i in stride(from: 0, to: Quran.verseCount, by: 97) {
            XCTAssertEqual(q.index(of: q.ref(at: i)), i)
        }
        XCTAssertEqual(q.ref(at: 6235), VerseRef(114, 6))
        XCTAssertEqual(q.page(of: VerseRef(2, 255)), 42)
        XCTAssertEqual(q.page(of: VerseRef(18, 1)), 293)
        XCTAssertEqual(q.page(of: VerseRef(36, 1)), 440)
    }

    func testJuzPages() {
        XCTAssertEqual(q.pages(inJuz: 1), 1...21)
        XCTAssertEqual(q.pages(inJuz: 2).lowerBound, 22)
        XCTAssertEqual(q.pages(inJuz: 30), 582...604)
        // Juz cover every page with no gaps. Some juz start mid-page (juz 4 starts at 3:93
        // on page 62), so neighbouring juz may share one page.
        var expected = 1
        for j in 1...30 {
            let r = q.pages(inJuz: j)
            XCTAssertTrue(r.lowerBound == expected || r.lowerBound == expected - 1, "juz \(j)")
            expected = r.upperBound + 1
        }
        XCTAssertEqual(expected, 605)
        XCTAssertEqual(q.pages(inJuz: 4).lowerBound, 62)
        XCTAssertEqual(q.juz(ofPage: 22), 2)
        XCTAssertEqual(q.juz(ofPage: 604), 30)

        // Every juz opens on the first page of its range, at its own first verse.
        for j in 1...30 {
            let first = q.firstVerse(ofJuz: j)
            XCTAssertEqual(q.juz(of: first), j, "juz \(j)")
            XCTAssertEqual(q.page(of: first), q.pages(inJuz: j).lowerBound, "juz \(j)")
            if first.aya > 1 || first.sura > 1 { XCTAssertEqual(q.juz(of: q.ref(at: q.index(of: first) - 1)), j - 1) }
        }
        // Where a juz begins mid-page, the page's first verse is still in the juz before it.
        XCTAssertEqual(q.firstVerse(ofJuz: 26), VerseRef(46, 1))
        XCTAssertEqual(q.firstVerse(onPage: 502), VerseRef(45, 33))
        XCTAssertEqual(q.juz(ofPage: 502), 25)
        XCTAssertEqual(q.firstVerse(ofJuz: 7), VerseRef(5, 82))
        XCTAssertEqual(q.verses(onPage: 121).last, VerseRef(5, 82))
    }

    func testBasmalaSplitNeverChangesText() {
        let fatiha = q.displayParts(VerseRef(1, 1))
        XCTAssertNil(fatiha.basmala)
        XCTAssertEqual(fatiha.body, q.basmala)

        let tawba = q.displayParts(VerseRef(9, 1))
        XCTAssertNil(tawba.basmala)

        for s in 2...114 where s != 9 {
            let ref = VerseRef(s, 1)
            let parts = q.displayParts(ref)
            XCTAssertNotNil(parts.basmala, "sura \(s)")
            XCTAssertTrue(parts.basmala!.hasSuffix("ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"), "sura \(s)")
            // Joining the parts back gives the exact Tanzil text.
            XCTAssertEqual((parts.basmala ?? "") + " " + parts.body, q.text(ref), "sura \(s)")
        }
    }

    func testTextIsVerbatimTanzil() {
        XCTAssertEqual(q.text(VerseRef(112, 2)), "ٱللَّهُ ٱلصَّمَدُ")
        XCTAssertEqual(q.displayParts(VerseRef(112, 1)).body, "قُلْ هُوَ ٱللَّهُ أَحَدٌ")
        XCTAssertTrue(q.isSajda(VerseRef(96, 19)))
        XCTAssertEqual(q.quarter(of: VerseRef(2, 26)), 2)
    }
}

final class DayKeyTests: XCTestCase {
    /// The record's calendar starts its weeks on Sunday. 8 Feb 2027 is a Monday.
    func testWeekdayCountsFromSunday() {
        XCTAssertEqual(DayKey(year: 2027, month: 2, day: 8).weekday, 1)
        XCTAssertEqual((0..<8).map { DayKey(year: 2027, month: 2, day: 28).adding(days: $0).weekday }, [0, 1, 2, 3, 4, 5, 6, 0])
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 26).weekday, 6)
    }

    func testArithmetic() {
        let d = DayKey(year: 2027, month: 2, day: 28)
        XCTAssertEqual(d.next, DayKey(year: 2027, month: 3, day: 1))
        XCTAssertEqual(DayKey(year: 2027, month: 1, day: 1).previous, DayKey(year: 2026, month: 12, day: 31))
        XCTAssertEqual(DayKey(year: 2027, month: 3, day: 9).days(since: DayKey(year: 2027, month: 2, day: 8)), 29)
        XCTAssertEqual(DayKey(string: "2027-02-08"), DayKey(year: 2027, month: 2, day: 8))
    }

    func testCodableAsDictionaryKey() throws {
        let dict = [DayKey(year: 2027, month: 2, day: 8): 3]
        let data = try JSONEncoder().encode(dict)
        XCTAssertEqual(String(data: data, encoding: .utf8), #"{"2027-02-08":3}"#)
        XCTAssertEqual(try JSONDecoder().decode([DayKey: Int].self, from: data), dict)
    }

    func testWirdClockAfterFajr() {
        let tz = TimeZone(identifier: "Asia/Riyadh")!
        let clock = WirdClock(timeZone: tz, resetMinute: 5 * 60)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let oneAM = cal.date(from: DateComponents(year: 2027, month: 2, day: 10, hour: 1))!
        let sixAM = cal.date(from: DateComponents(year: 2027, month: 2, day: 10, hour: 6))!
        XCTAssertEqual(clock.day(for: oneAM), DayKey(year: 2027, month: 2, day: 9))
        XCTAssertEqual(clock.day(for: sixAM), DayKey(year: 2027, month: 2, day: 10))
    }
}

final class PlannerTests: XCTestCase {
    let start = DayKey(year: 2027, month: 2, day: 8)
    var end: DayKey { start.adding(days: 29) } // 30 days

    func testKhatmahTarget() {
        let goal = WirdGoal.khatmah(count: 1, start: start, end: end)
        XCTAssertEqual(WirdPlanner.target(for: goal, on: start, pagesReadBefore: 0), 20) // 604/30 = 20.13
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 1, days: 30), 20)
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 1, days: 29), 21)
        XCTAssertEqual(WirdPlanner.pagesPerDay(khatmahs: 2, days: 30), 40)
        // Fell behind: 10 days in, only 100 pages read -> 504 / 20 days = 25.2.
        XCTAssertEqual(WirdPlanner.target(for: goal, on: start.adding(days: 10), pagesReadBefore: 100), 25)
        // Finished early.
        XCTAssertEqual(WirdPlanner.target(for: goal, on: start.adding(days: 25), pagesReadBefore: 604), 0)
        // A small remainder below the original daily pace can still be finished today.
        XCTAssertEqual(WirdPlanner.target(for: goal, on: end.adding(days: 3), pagesReadBefore: 600), 4)
    }

    func testSkyPhaseThroughTheDay() throws {
        let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: "الرياض")
        let t = try XCTUnwrap(PrayerCalculator.times(on: DayKey(year: 2027, month: 2, day: 19), at: riyadh, method: .ummAlQura))
        XCTAssertEqual(SkyPhase.at(t.fajr.addingTimeInterval(-40 * 60), times: t), .night)
        XCTAssertEqual(SkyPhase.at(t.fajr, times: t), .dawn)
        XCTAssertEqual(SkyPhase.at(t.fajr.addingTimeInterval(30 * 60), times: t), .dawn)
        XCTAssertEqual(SkyPhase.at(t.dhuhr, times: t), .day)
        XCTAssertEqual(SkyPhase.at(t.asr.addingTimeInterval(60), times: t), .golden)
        XCTAssertEqual(SkyPhase.at(t.maghrib, times: t), .sunset)
        XCTAssertEqual(SkyPhase.at(t.isha, times: t), .night)
        XCTAssertTrue(SkyPhase.night.isDark && SkyPhase.sunset.isDark && !SkyPhase.golden.isDark)
    }

    func testTheAfternoonAndTheSunsetPassThroughTheirOwnFrames() throws {
        let t = try XCTUnwrap(PrayerCalculator.times(on: DayKey(year: 2027, month: 2, day: 19), at: PrayerLocation(
            latitude: 24.71, longitude: 46.68, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil), method: .ummAlQura))
        // Never blue straight into orange, nor orange straight into purple.
        var frames: [SkyFrame] = []
        for minute in 0...Int(t.isha.timeIntervalSince(t.dhuhr) / 60) {
            let m = SkyMoment.at(t.dhuhr.addingTimeInterval(Double(minute) * 60), times: t)
            for frame in [m.from, m.to] where frames.last != frame && !frames.contains(frame) { frames.append(frame) }
            XCTAssertTrue((0...1).contains(m.mix))
        }
        XCTAssertEqual(frames, [.dhuhr, .afternoon, .asr, .glow, .maghrib, .isha])
        // Light words come with the glow, about half an hour before Maghrib, and stay.
        XCTAssertFalse(SkyMoment.at(t.maghrib.addingTimeInterval(-45 * 60), times: t).dominant.isDark)
        for minute in 0...25 {
            XCTAssertTrue(SkyMoment.at(t.maghrib.addingTimeInterval(-Double(minute) * 60), times: t).dominant.isDark, "\(minute)")
        }
    }

    func testSkyMomentMatchesTheMinisAtPrayerTimes() throws {
        let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: "الرياض")
        let t = try XCTUnwrap(PrayerCalculator.times(on: DayKey(year: 2027, month: 2, day: 19), at: riyadh, method: .ummAlQura))
        // At each prayer the house shows that prayer's frame alone, sun and moon included: the very
        // picture on that prayer's pause card.
        for (date, frame) in [(t.fajr, SkyFrame.fajr), (t.dhuhr, .dhuhr), (t.asr, .asr), (t.maghrib, .maghrib), (t.isha, .isha)] {
            let m = SkyMoment.at(date, times: t)
            XCTAssertEqual(m.mix < 0.001 ? m.from : m.to, frame)
            XCTAssertTrue(m.mix < 0.001 || m.mix > 0.999)
            XCTAssertTrue(m.looksLike(.still(frame)), "\(frame): \(m) vs \(SkyMoment.still(frame))")
        }
        // The night holds until the last half hour before Fajr; the dawn frame holds a while after it.
        XCTAssertTrue(SkyMoment.at(t.fajr.addingTimeInterval(-40 * 60), times: t).looksLike(.still(.isha)))
        XCTAssertTrue(SkyMoment.at(t.fajr.addingTimeInterval(20 * 60), times: t).looksLike(.still(.fajr)))
        // Between prayers it is a blend, and it only moves forwards.
        let a = SkyMoment.at(t.asr.addingTimeInterval(40 * 60), times: t)
        let b = SkyMoment.at(t.asr.addingTimeInterval(80 * 60), times: t)
        XCTAssertEqual(a.from, .asr); XCTAssertEqual(a.to, .glow)
        XCTAssertGreaterThan(b.mix, a.mix)
        // The sun only goes one way, right to left, and is gone at night.
        var lastX = 2.0
        for minutes in stride(from: 0.0, through: 11 * 60, by: 20) {
            if let sun = SkyMoment.at(t.sunrise.addingTimeInterval(minutes * 60), times: t).sun {
                XCTAssertLessThan(sun.x, lastX); lastX = sun.x
            }
        }
        XCTAssertNil(SkyMoment.at(t.isha, times: t).sun)
    }

    func testCatchUp() {
        let start = DayKey(year: 2027, month: 2, day: 8)
        let end = start.adding(days: 28) // 29 days: pace 21
        let goal = WirdGoal.khatmah(count: 1, start: start, end: end)
        // On pace on day 5 (84 pages read): nothing to say.
        XCTAssertNil(WirdPlanner.catchUp(for: goal, on: start.adding(days: 4), pagesReadBefore: 84))
        // Day 12 with only 120 read: 484 left over 18 days = 27 a day.
        let c = WirdPlanner.catchUp(for: goal, on: start.adding(days: 11), pagesReadBefore: 120)
        XCTAssertEqual(c, CatchUp(perDay: 27, pace: 21, daysLeft: 18, perDayIfExtended: 19))
        // Daily goals never "fall behind".
        XCTAssertNil(WirdPlanner.catchUp(for: .daily(pages: 5), on: start, pagesReadBefore: 0))
    }

    func testMoveFinishKeepsProgress() {
        let start = DayKey(year: 2027, month: 2, day: 8)
        var s = WirdState(goal: .khatmah(count: 1, start: start, end: start.adding(days: 28)))
        let day12 = start.adding(days: 11)
        for page in 1...120 { s.markRead(page: page, day: start) }
        _ = s.record(for: day12)
        XCTAssertEqual(s.days[day12]?.target, 27)
        s.markRead(page: 121, day: day12)
        s.moveFinish(to: start.adding(days: 35), today: day12)
        XCTAssertEqual(s.goalPagesRead, 121)
        XCTAssertEqual(s.days[day12]?.target, 19)   // 484 over 25 days
        XCTAssertEqual(s.days[day12]?.pages.count, 1)
    }

    func testPrayerSplitOverChosenPrayers() {
        XCTAssertEqual(WirdPlanner.prayerSplit(21, over: [.fajr, .maghrib]), [11, 0, 0, 10, 0])
        XCTAssertEqual(WirdPlanner.prayerSplit(20, over: Set(PrayerSlot.obligatory)), [4, 4, 4, 4, 4])
        XCTAssertEqual(WirdPlanner.prayerSplit(5, over: [.isha]), [0, 0, 0, 0, 5])
        XCTAssertEqual(WirdPlanner.prayerSplit(20, over: []), [4, 4, 4, 4, 4])
        XCTAssertEqual(WirdPlanner.prayerSplit(21, over: [.maghrib, .fajr, .taraweeh]).reduce(0, +), 21)
    }

    func testPrayerSplit() {
        XCTAssertEqual(WirdPlanner.prayerSplit(20), [4, 4, 4, 4, 4])
        XCTAssertEqual(WirdPlanner.prayerSplit(13), [3, 3, 3, 2, 2])
        XCTAssertEqual(WirdPlanner.prayerSplit(2), [1, 1, 0, 0, 0])
    }

    func testDailyGoal() {
        XCTAssertEqual(WirdPlanner.target(for: .daily(pages: 5), on: start, pagesReadBefore: 999), 5)
    }
}

final class StateTests: XCTestCase {
    let d1 = DayKey(year: 2027, month: 2, day: 8)

    func testMarkingAndCompletion() {
        var s = WirdState(goal: .daily(pages: 3))
        XCTAssertEqual(s.markRead(page: 1, day: d1), .counted)
        XCTAssertEqual(s.markRead(page: 1, day: d1), .alreadyCounted)
        XCTAssertEqual(s.markRead(page: 2, day: d1), .counted)
        XCTAssertEqual(s.markRead(page: 3, day: d1), .completedWird)
        XCTAssertEqual(s.nextPage, 4)
        XCTAssertEqual(s.markRead(page: 4, day: d1), .counted) // extra pages still count
        XCTAssertEqual(s.existingRecord(for: d1)?.pages.count, 4)
    }

    func testKhatmahWraps() {
        var s = WirdState(goal: .daily(pages: 2))
        for p in 1..<603 { s.markRead(page: p, day: d1.adding(days: -1 - p / 20)) }
        XCTAssertEqual(s.markRead(page: 603, day: d1), .counted)
        XCTAssertEqual(s.markRead(page: 604, day: d1), .completedKhatmah(wirdAlsoCompleted: true))
        XCTAssertEqual(s.nextPage, 1)
        XCTAssertEqual(s.khatmahsCompleted, 1)
    }

    func testStreakWithPauseAndToday() {
        var s = WirdState(goal: .daily(pages: 1))
        for i in 0..<3 { s.markRead(page: i + 1, day: d1.adding(days: i)) }    // days 0,1,2
        s.pausedDays.insert(d1.adding(days: 3))                                // day 3 paused
        s.markRead(page: 10, day: d1.adding(days: 4))                          // day 4
        XCTAssertEqual(s.streak(asOf: d1.adding(days: 4)), 4)
        // Day 5 not read yet: streak still shows yesterday's chain.
        XCTAssertEqual(s.streak(asOf: d1.adding(days: 5)), 4)
        // Day 6 with day 5 missed: streak is broken.
        XCTAssertEqual(s.streak(asOf: d1.adding(days: 6)), 0)
        XCTAssertEqual(s.longestStreak(), 4)
    }

    func testReadingExactlyTheTargetFinishesOnTheLastDay() {
        let d1 = DayKey(year: 2027, month: 2, day: 8)
        let goal = WirdGoal.khatmah(count: 1, start: d1, end: d1.adding(days: 29))
        var s = WirdState(goal: goal)
        var page = 1
        for i in 0..<30 {
            let day = d1.adding(days: i)
            let target = s.record(for: day).target
            XCTAssertTrue((20...21).contains(target) || i == 29, "day \(i): \(target)")
            for _ in 0..<target where page <= 604 { s.markRead(page: page, day: day); page += 1 }
        }
        XCTAssertEqual(page, 605)
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertEqual(s.streak(asOf: d1.adding(days: 29)), 30)
    }

    func testTargetFixedForTheDay() {
        let goal = WirdGoal.khatmah(count: 1, start: d1, end: d1.adding(days: 29))
        var s = WirdState(goal: goal)
        XCTAssertEqual(s.record(for: d1).target, 20)
        for p in 1...20 { s.markRead(page: p, day: d1) }
        // Target for today doesn't move as pages are read.
        XCTAssertEqual(s.record(for: d1).target, 20)
        XCTAssertTrue(s.record(for: d1).isComplete)
        // Tomorrow: 584 left over 29 days -> 20.1.
        XCTAssertEqual(s.record(for: d1.next).target, 20)
    }

    func testStateRoundTripsAsJSON() throws {
        var s = WirdState(goal: .khatmah(count: 1, start: d1, end: d1.adding(days: 29)))
        s.markRead(page: 1, day: d1)
        s.togglePrayer(.fajr, day: d1)
        s.toggleShawwalFast(2, hijriYear: 1448)
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(WirdState.self, from: data), s)
    }
}

final class HijriTests: XCTestCase {
    let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    func testRamadan1448() {
        let cal = HijriCalendar(timeZone: riyadh)
        let r = cal.ramadan(ofHijriYear: 1448)!
        XCTAssertEqual(r.start, DayKey(year: 2027, month: 2, day: 8))
        XCTAssertEqual(cal.date(for: r.start), HijriDate(year: 1448, month: 9, day: 1))
        XCTAssertEqual(cal.currentOrNextRamadan(from: DayKey(year: 2026, month: 12, day: 7))?.start, r.start)
    }

    func testSeasons() {
        let cal = HijriCalendar(timeZone: riyadh)
        let r = cal.ramadan(ofHijriYear: 1448)!
        XCTAssertEqual(cal.season(on: r.start.adding(days: -10)), .preRamadan(daysLeft: 10))
        let day20 = r.start.adding(days: 19)
        let s20 = cal.season(on: day20)          // daytime of 20 Ramadan: tonight is night 21
        XCTAssertTrue(s20.isLastTenNights)
        XCTAssertTrue(s20.isOddLastTenNight)
        XCTAssertFalse(cal.season(on: day20, beforeFajr: true).isLastTenNights) // still night 20
        XCTAssertEqual(cal.season(on: r.end.next), .eid(day: 1))
        XCTAssertEqual(cal.season(on: r.end.adding(days: 5)), .shawwal(day: 5))
    }

    func testAdjustment() {
        let base = HijriCalendar(timeZone: riyadh)
        let plus = HijriCalendar(adjustment: 1, timeZone: riyadh)
        let r = base.ramadan(ofHijriYear: 1448)!
        XCTAssertEqual(plus.ramadan(ofHijriYear: 1448)!.start, r.start.adding(days: -1))
        XCTAssertEqual(plus.date(for: r.start.adding(days: -1)).day, 1)
    }
}

final class PrayerTests: XCTestCase {
    func testMakkahTimesAreSane() throws {
        let day = DayKey(year: 2027, month: 2, day: 8)
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: .makkah, method: .ummAlQura))
        XCTAssertLessThan(t.fajr, t.sunrise); XCTAssertLessThan(t.sunrise, t.dhuhr)
        XCTAssertLessThan(t.dhuhr, t.asr); XCTAssertLessThan(t.asr, t.maghrib); XCTAssertLessThan(t.maghrib, t.isha)
        XCTAssertEqual(t.isha.timeIntervalSince(t.maghrib), 90 * 60, accuracy: 60)
        let ramadan = try XCTUnwrap(PrayerCalculator.times(on: day, at: .makkah, method: .ummAlQura, inRamadan: true))
        XCTAssertEqual(ramadan.isha.timeIntervalSince(ramadan.maghrib), 120 * 60, accuracy: 60)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = PrayerLocation.makkah.timeZone
        let fajrHour = cal.component(.hour, from: t.fajr)
        XCTAssertEqual(fajrHour, 5)
        XCTAssertEqual(t.next(after: t.fajr.addingTimeInterval(60))?.slot, .dhuhr)
    }

    func testMethodByCountry() {
        XCTAssertEqual(PrayerMethod.forCountry("sa"), .ummAlQura)
        XCTAssertEqual(PrayerMethod.forCountry("AE"), .dubai)
        XCTAssertEqual(PrayerMethod.forCountry("NZ"), .newZealand)
        XCTAssertEqual(PrayerMethod.forCountry(nil), .muslimWorldLeague)
    }
}

final class CircleTests: XCTestCase {
    func testSplit() {
        let five = KhatmahSplit.assign(memberIDs: ["a", "b", "c", "d", "e"])
        XCTAssertEqual(five.count, 30)
        XCTAssertEqual(five.filter { $0.memberID == "a" }.map(\.juz), [1, 2, 3, 4, 5, 6])
        let four = KhatmahSplit.assign(memberIDs: ["a", "b", "c", "d"])
        XCTAssertEqual(four.filter { $0.memberID == "a" }.count, 8)
        XCTAssertEqual(four.filter { $0.memberID == "d" }.count, 7)
        XCTAssertEqual(KhatmahSplit.makeCode().count, 8)
    }

    func testDecodeCirclesFromSupabase() throws {
        let json = """
        [{"id":"c1","name":"عائلة","dedication":"ختمة لروح الوالد","code":"K7Q2MX","max_members":5,"khatmahs_completed":1,
          "members":[{"id":"u1","name":"عبدالله","day":"2027-02-19","today_pages":12,"today_target":20,"streak":11},
                     {"id":"u2","name":"نورة","day":"2027-02-18","today_pages":20,"today_target":20,"streak":4}],
          "juz":[{"juz":1,"user_id":"u1","done":true},{"juz":2,"user_id":null,"done":false}]}]
        """
        let circles = try SupabaseCircles.decodeCircles(Data(json.utf8), today: "2027-02-19")
        XCTAssertEqual(circles.count, 1)
        XCTAssertEqual(circles[0].dedication, "ختمة لروح الوالد")
        XCTAssertEqual(circles[0].members[0].todayPages, 12)
        XCTAssertEqual(circles[0].members[1].todayPages, 0) // yesterday's progress doesn't count today
        XCTAssertEqual(circles[0].members[1].todayTarget, 0)
        XCTAssertEqual(circles[0].members[0].streak, 0)
        XCTAssertEqual(circles[0].khatmah[1].memberID, nil)
        XCTAssertEqual(try SupabaseCircles.decodeCircles(Data("[]".utf8)).count, 0)
    }

    /// Whoever joins after a khatmah is finished finds the next one, and isn't in the last one's picture.
    func testAFinishedKhatmahIsTheirsWhoWereThere() throws {
        let json = #"""
        [{"id":"c1","name":"عائلة","code":"K7Q2MXAF","khatmahs_completed":1,"finished_at":1803200400,"my_member_id":"m1",
          "members":[{"id":"m1","name":"أ","today_pages":0,"today_target":0,"finished_parts":"7 8 22"},
                     {"id":"m2","name":"ب","today_pages":0,"today_target":0,"joined_since":true}],
          "juz":[{"juz":1,"user_id":"m1","done":false},{"juz":2,"user_id":"m2","done":false}]}]
        """#
        var house = try XCTUnwrap(try SupabaseCircles.decodeCircles(Data(json.utf8), userID: "me").first)
        XCTAssertEqual(house.finishedAt, Date(timeIntervalSince1970: 1_803_200_400))
        XCTAssertEqual(house.finishers.map(\.id), ["me"])
        XCTAssertEqual(house.members.map(\.finishedParts), [[7, 8, 22], nil])
        XCTAssertTrue(house.hasJustFinished(for: "me"))
        XCTAssertFalse(house.hasJustFinished(for: "m2"))
        house.khatmah[1].done = true
        XCTAssertFalse(house.hasJustFinished(for: "me"))
    }

    func testArabicNumerals() {
        XCTAssertEqual(ArabicNumerals.string(2027), "٢٠٢٧")
        XCTAssertEqual(20.ar, "٢٠")
        XCTAssertEqual(ArabicNumerals.convert("12 / 20"), "١٢ / ٢٠")
    }
}
