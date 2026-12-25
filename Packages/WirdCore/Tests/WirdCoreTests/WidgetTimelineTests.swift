import XCTest
@testable import WirdCore

final class WidgetTimelineTests: XCTestCase {
    private let riyadh = PrayerLocation(latitude: 24.71, longitude: 46.68, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: "الرياض")
    private let day = DayKey(year: 2027, month: 2, day: 19)

    private func date(_ day: DayKey, _ h: Int, _ m: Int = 0) -> Date {
        day.startDate(in: riyadh.timeZone).addingTimeInterval(Double(h * 60 + m) * 60)
    }

    private func snapshot(read: Int = 12, target: Int = 21, paused: Bool = false, resetsAtFajr: Bool = true) -> WidgetSnapshot {
        WidgetSnapshot(day: day, target: target, pagesRead: read, paused: paused,
                       upcoming: [day.next: 22, day.adding(days: 2): 23],
                       location: riyadh, method: .ummAlQura, hanafiAsr: false, resetsAtFajr: resetsAtFajr,
                       hijriAdjustment: 0, ramadanLength: [:], prayerDay: day, prayed: [.fajr, .dhuhr], place: "الكهف")
    }

    func testNow() {
        let m = WidgetTimeline.moment(snapshot(), at: date(day, 17, 5))
        XCTAssertEqual(m.pagesLeft, 9)
        XCTAssertEqual(m.litWindows, 1)
        XCTAssertFalse(m.isDone)
        XCTAssertEqual(m.current, .asr)
        XCTAssertEqual(m.next?.slot, .maghrib)
        XCTAssertEqual(m.prayed, [.fajr, .dhuhr])
        XCTAssertEqual(m.prayers.map(\.slot), PrayerSlot.obligatory)
    }

    func testANewReadingDayStartsAtFajrByItself() {
        let s = snapshot(read: 21)
        XCTAssertTrue(WidgetTimeline.moment(s, at: date(day, 23)).isDone)
        // After midnight and before Fajr it is still yesterday's reading and yesterday's prayers.
        let night = WidgetTimeline.moment(s, at: date(day.next, 2))
        XCTAssertTrue(night.isDone)
        XCTAssertEqual(night.prayed, [.fajr, .dhuhr])
        XCTAssertEqual(night.next?.slot, .fajr)
        XCTAssertEqual(night.current, .isha)
        let morning = WidgetTimeline.moment(s, at: date(day.next, 9))
        XCTAssertEqual(morning.target, 22)
        XCTAssertEqual(morning.pagesLeft, 22)
        XCTAssertEqual(morning.prayed, [])
        XCTAssertEqual(morning.litWindows, 0)
    }

    func testTheDoorStaysOpenAfterAFinishedKhatmahUntilTheNextOne() {
        var s = snapshot(read: 21)
        XCTAssertTrue(WidgetTimeline.moment(s, at: date(day, 17)).doorOpen)
        XCTAssertFalse(WidgetTimeline.moment(s, at: date(day.next, 9)).doorOpen)
        s.finished = true
        s.upcoming = [day.next: 0, day.adding(days: 2): 20]       // the next khatmah begins on the second day
        XCTAssertTrue(WidgetTimeline.moment(s, at: date(day.next, 9)).doorOpen)
        XCTAssertFalse(WidgetTimeline.moment(s, at: date(day.adding(days: 2), 9)).doorOpen)
    }

    func testTheDoorIsHomesOnADayThatEndsAnotherWay() {
        // The last pages confirmed as read on paper finish the khatmah and leave today's own count where it was.
        let plan = WirdGoal.khatmah(count: 1, start: day.adding(days: -29), end: day)
        var state = WirdState(goal: plan)
        for page in 1...604 where page != 300 { state.markRead(page: page, day: page <= 590 ? day.previous : day) }
        state.days[day]?.target = 21
        XCTAssertEqual(state.confirmPaperReading(on: day), .completedKhatmah(wirdAlsoCompleted: false))
        XCTAssertTrue(state.isKhatmahGoalFinished)
        XCTAssertEqual(state.days[day]?.isComplete, false)
        var s = snapshot(read: 14)
        s.finished = true
        s.upcoming = state.plannedTargets(after: day, days: 2)
        XCTAssertTrue(WidgetTimeline.moment(s, at: date(day, 17)).doorOpen)
        XCTAssertTrue(WidgetTimeline.moment(s, at: date(day.next, 9)).doorOpen)
        // A day off set once its pages were read: Home's door stays open and its windows lit.
        let rest = WidgetTimeline.moment(snapshot(read: 21, paused: true), at: date(day, 17))
        XCTAssertTrue(rest.doorOpen)
        XCTAssertEqual(rest.litWindows, DayRecord.windows)
        XCTAssertFalse(WidgetTimeline.moment(snapshot(paused: true), at: date(day, 17)).doorOpen)
    }

    func testMidnightReset() {
        let s = snapshot(read: 21, resetsAtFajr: false)
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(day.next, 1)).pagesLeft, 22)
        XCTAssertTrue(WidgetTimeline.moments(s, from: date(day, 20)).contains { $0.date == date(day.next, 0) })
    }

    func testAPausedDayAsksForNothingAndEndsWithTheDay() {
        let s = snapshot(paused: true)
        let m = WidgetTimeline.moment(s, at: date(day, 17))
        XCTAssertFalse(m.hasReading)
        XCTAssertEqual(m.pagesLeft, 0)
        XCTAssertFalse(m.isDone)
        XCTAssertTrue(WidgetTimeline.moment(s, at: date(day.next, 9)).hasReading)
    }

    func testPastThePlannedDaysTheLastTargetStands() {
        XCTAssertEqual(WidgetTimeline.moment(snapshot(), at: date(day.adding(days: 9), 9)).target, 23)
    }

    func testTimelineTurnsAtEveryPrayerInOrder() {
        let now = date(day, 11, 20)
        let moments = WidgetTimeline.moments(snapshot(), from: now)
        XCTAssertEqual(moments.first?.date, now)
        XCTAssertEqual(moments.map(\.date), moments.map(\.date).sorted())
        XCTAssertEqual(Set(moments.map(\.date)).count, moments.count)
        XCTAssertLessThan(moments.count, 50)
        for slot in PrayerSlot.obligatory {
            XCTAssertTrue(moments.contains { m in m.current == slot && m.prayers.contains { $0.slot == slot && $0.time == m.date } }, "\(slot)")
        }
        // Each entry's next prayer is still ahead of it.
        XCTAssertTrue(moments.allSatisfy { m in m.next.map { $0.time > m.date } ?? false })
    }

    func testYesterdaysIshaAfterMidnightTurnsTheTimeline() throws {
        // Invercargill, 22 December: Isha at 00:11. Asked just after midnight, the widget kept it as
        // «the next prayer» until 01:00.
        let tz = try XCTUnwrap(TimeZone(identifier: "Pacific/Auckland"))
        var s = snapshot()
        s.location = PrayerLocation(latitude: -46.41, longitude: 168.35, timeZoneID: tz.identifier, countryCode: "NZ", cityName: nil)
        s.method = .muslimWorldLeague
        let evening = DayKey(year: 2026, month: 12, day: 21)
        let isha = try XCTUnwrap(PrayerCalculator.times(on: evening, at: s.location, method: s.method)).isha
        let now = evening.next.startDate(in: tz).addingTimeInterval(60)
        XCTAssertGreaterThan(isha, now, "fixture: Isha falls after midnight")
        let moments = WidgetTimeline.moments(s, from: now)
        XCTAssertEqual(moments.first?.next?.slot, .isha)
        XCTAssertEqual(moments.first { $0.date == isha }?.next?.slot, .fajr)
        XCTAssertTrue(moments.allSatisfy { m in m.next.map { $0.time > m.date } ?? false })
    }

    func testAKhatmahWaitingForRamadanNamesItsFirstSura() {
        // The app stays closed over 1 Ramadan: 21 pages «from an-Nisa'», where the warm-up had stopped,
        // while the app itself opens al-Fatiha.
        var s = snapshot()
        s.waiting = .init(start: day.next, place: "الفاتحة")
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(day, 22)).place, "الكهف")
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(day.next, 2)).place, "الكهف")       // before Fajr
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(day.next, 9)).place, "الفاتحة")
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(day.adding(days: 5), 9)).place, "الفاتحة")
    }

    func testAnOlderSnapshotStillDraws() throws {
        // As the version before `waiting` wrote it.
        let old = #"{"day":"2027-02-19","hanafiAsr":false,"hijriAdjustment":0,"location":{"cityName":"الرياض","countryCode":"SA","latitude":24.71,"longitude":46.68,"timeZoneID":"Asia/Riyadh"},"method":"ummAlQura","pagesRead":12,"paused":false,"place":"الكهف","prayed":["fajr","dhuhr"],"prayerDay":"2027-02-19","ramadanLength":{},"resetsAtFajr":true,"target":21,"upcoming":{"2027-02-20":22,"2027-02-21":23}}"#
        XCTAssertEqual(try JSONDecoder().decode(WidgetSnapshot.self, from: Data(old.utf8)), snapshot())
        // One value this version can't read falls back alone; without its day there is nothing to draw.
        let odd = old.replacingOccurrences(of: #""ummAlQura""#, with: #""later""#).replacingOccurrences(of: #"["fajr","dhuhr"]"#, with: #"["fajr","later"]"#)
        let back = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(odd.utf8))
        XCTAssertEqual(back.method, .ummAlQura)
        XCTAssertEqual(back.prayed, [.fajr])
        XCTAssertEqual(back.target, 21)
        XCTAssertThrowsError(try JSONDecoder().decode(WidgetSnapshot.self, from: Data("{}".utf8)))
    }

    func testFarNorthWithoutTimesStillTurns() {
        var s = snapshot()
        s.location = PrayerLocation(latitude: 78.2, longitude: 15.6, timeZoneID: "Arctic/Longyearbyen", countryCode: "NO", cityName: nil)
        s.method = .muslimWorldLeague
        let moments = WidgetTimeline.moments(s, from: date(day, 12))
        XCTAssertGreaterThan(moments.count, 10)
    }

    func testSnapshotRoundTripAndSavesOnlyChanges() throws {
        let s = snapshot()
        let back = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
        let suite = "widget-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)
        defer { defaults?.removePersistentDomain(forName: suite) }
        XCTAssertTrue(s.save(to: defaults))
        XCTAssertFalse(s.save(to: defaults))
        XCTAssertEqual(WidgetSnapshot.load(from: defaults), s)
    }

    func testPlannedTargetKnowsTheKhatmahWaitingForRamadan() {
        let state = WirdState(goal: .daily(pages: 5))
        let ramadan = WirdGoal.khatmah(count: 1, start: day, end: day.adding(days: 28))
        XCTAssertEqual(state.plannedTarget(on: day.previous, scheduled: ramadan), 5)
        XCTAssertEqual(state.plannedTarget(on: day, scheduled: ramadan), 21)
        XCTAssertEqual(state.plannedTarget(on: day), 5)
    }

    func testAPhoneClosedSinceDecemberAsksForRamadansPagesInRamadan() {
        // A khatmah chosen on 27 December, six weeks ahead, and the app never opened again: the widget named
        // al-Fatiha with the warm-up's five pages until Eid, while the app, once opened, asked for 21 and more.
        let chosen = DayKey(year: 2026, month: 12, day: 27), first = DayKey(year: 2027, month: 2, day: 8)
        let ramadan = WirdGoal.khatmah(count: 1, start: first, end: first.adding(days: 28)), state = WirdState(goal: .daily(pages: 5))
        var s = snapshot(read: 0, target: 5)
        s.day = chosen
        s.upcoming = state.plannedTargets(after: chosen, days: WidgetSnapshot.daysAhead, scheduled: ramadan)
        for offset in 1...70 {
            let day = chosen.adding(days: offset)
            XCTAssertEqual(WidgetTimeline.moment(s, at: date(day, 12)).target, state.plannedTarget(on: day, scheduled: ramadan), "\(day)")
        }
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(first.previous, 12)).target, 5)
        XCTAssertEqual(WidgetTimeline.moment(s, at: date(first, 12)).target, 21)
    }
}
