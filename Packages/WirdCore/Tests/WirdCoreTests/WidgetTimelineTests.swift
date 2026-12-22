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
        XCTAssertEqual(m.litVents, 2)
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
        XCTAssertEqual(morning.litVents, 0)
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
}
