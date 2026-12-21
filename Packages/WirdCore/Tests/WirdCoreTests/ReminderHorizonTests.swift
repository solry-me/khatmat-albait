import XCTest
@testable import WirdCore

/// Prayer reminders fill the room iOS leaves past the week of nudges, and a last notice asks for
/// the app to be opened so they carry on (launch audit r43 #5).
final class ReminderHorizonTests: XCTestCase {
    let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil)
    let invercargill = PrayerLocation(latitude: -46.4132, longitude: 168.3538, timeZoneID: "Pacific/Auckland", countryCode: "NZ", cityName: nil)

    func options(_ location: PrayerLocation, prayers: Bool, reading: Bool, night: Int?) -> ReminderOptions {
        ReminderOptions(location: location, method: location.timeZoneID == "Asia/Riyadh" ? .ummAlQura : .muslimWorldLeague,
                        hanafiAsr: false, prayerReminders: prayers, splitAfterPrayers: true,
                        readingSlots: Set(PrayerSlot.obligatory), scheduledGoal: nil, resetsAtFajr: true,
                        readingReminders: reading, nightReminderMinute: night)
    }

    func at(_ day: DayKey, _ hour: Int, _ minute: Int, _ tz: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day.startDate(in: tz))!
    }

    func isPrayer(_ r: PlannedReminder) -> Bool {
        if case .prayer = r.kind { return true }
        return false
    }

    /// The civil days that have at least one prayer reminder.
    func prayerDays(_ plan: [PlannedReminder], _ tz: TimeZone) -> Set<DayKey> {
        Set(plan.filter(isPrayer).map { DayKey($0.date, timeZone: tz) })
    }

    func plan(_ o: ReminderOptions, now: Date, budget: Int? = ReminderPlanner.requestCap,
              state: WirdState = WirdState(goal: .daily(pages: 20))) -> [PlannedReminder] {
        ReminderPlanner.plan(o, state: state, hijri: HijriCalendar(timeZone: o.location.timeZone), now: now, budget: budget)
    }

    func testEveryToggleCombinationStaysWithinTheCapWithUniqueIdsAndANoticeAfterTheLastPrayer() {
        // The last ten nights of Ramadan 1448 (so night reminders are planned too), a winter
        // and a summer day, with and without the trial reminder taking a slot.
        let days: [(PrayerLocation, DayKey)] = [
            (riyadh, DayKey(year: 2027, month: 2, day: 27)),
            (riyadh, DayKey(year: 2027, month: 7, day: 1)),
            (invercargill, DayKey(year: 2026, month: 12, day: 21)),
        ]
        for (location, day) in days {
            let tz = location.timeZone
            for hour in [0, 10, 23] {
                let now = at(day, hour, 30, tz)
                for prayers in [true, false] {
                    for reading in [true, false] {
                        for night in [nil, 2 * 60, 22 * 60] as [Int?] {
                            for budget in [ReminderPlanner.requestCap, ReminderPlanner.requestCap - 1] {
                                let o = options(location, prayers: prayers, reading: reading, night: night)
                                let p = plan(o, now: now, budget: budget)
                                let label = "\(location.timeZoneID) \(day) \(hour):30 prayers=\(prayers) reading=\(reading) night=\(String(describing: night)) budget=\(budget)"
                                XCTAssertLessThanOrEqual(p.count, budget, label)
                                XCTAssertEqual(Set(p.map(\.id)).count, p.count, label)
                                XCTAssertTrue(p.allSatisfy { $0.date > now }, label)
                                let notices = p.filter { $0.kind == .reopen }
                                if prayers {
                                    XCTAssertEqual(notices.count, 1, label)
                                    let lastPrayer = p.filter(isPrayer).map(\.date).max()
                                    XCTAssertNotNil(lastPrayer, label)
                                    if let notice = notices.first, let lastPrayer {
                                        XCTAssertGreaterThan(notice.date, lastPrayer, label)
                                        XCTAssertEqual(notice.date, p.map(\.date).max(), label)
                                    }
                                    // More than the old week of prayers.
                                    XCTAssertGreaterThanOrEqual(prayerDays(p, tz).count, 8, label)
                                } else {
                                    XCTAssertTrue(notices.isEmpty, label)
                                    XCTAssertFalse(p.contains(where: isPrayer), label)
                                }
                                if !prayers, !reading, night == nil { XCTAssertTrue(p.isEmpty, label) }
                            }
                        }
                    }
                }
            }
        }
    }

    func testPrayersOnlyCoverAboutElevenDaysAndFillTheRoom() {
        let day = DayKey(year: 2027, month: 7, day: 1)
        let tz = riyadh.timeZone
        let p = plan(options(riyadh, prayers: true, reading: false, night: nil), now: at(day, 10, 0, tz))
        // Today from Dhuhr (4), then whole days of five, with one slot for the notice.
        XCTAssertEqual(p.count, ReminderPlanner.requestCap)
        XCTAssertEqual(p.filter(isPrayer).count, 4 + 5 * 11)
        XCTAssertEqual(prayerDays(p, tz).count, 12)
        XCTAssertEqual(p.last?.kind, .reopen)
        XCTAssertEqual(p.last?.id, "reopen-\(day.adding(days: 11))")
        // Whole days only: the last planned day ends with Isha.
        let last = p.filter(isPrayer).last
        XCTAssertEqual(last?.id, "prayer-\(day.adding(days: 11))-isha")
    }

    func testReadingNudgesKeepTheirWeekAndLeavePrayersFewerDays() {
        let day = DayKey(year: 2027, month: 7, day: 1)
        let tz = riyadh.timeZone
        let now = at(day, 10, 0, tz)
        let withReading = plan(options(riyadh, prayers: true, reading: true, night: nil), now: now)
        let without = plan(options(riyadh, prayers: true, reading: false, night: nil), now: now)
        XCTAssertLessThan(prayerDays(withReading, tz).count, prayerDays(without, tz).count)
        XCTAssertGreaterThan(prayerDays(withReading, tz).count, 7)
        // Nudges stay inside the old week: today and the six days after it.
        let nudgeDays = Set(withReading.filter { $0.kind == .wird }.map { DayKey($0.date, timeZone: tz) })
        XCTAssertEqual(nudgeDays, Set((0..<7).map { day.adding(days: $0) }))
        // Prayers past the week still carry the day's projected pages, as the week's own do.
        XCTAssertTrue(withReading.contains { $0.id == "prayer-\(day.adding(days: 7))-isha" && $0.kind != .prayer(.isha, pages: 0) })
    }

    func testWithoutABudgetThePlanIsTheWeekAsBefore() {
        let day = DayKey(year: 2027, month: 7, day: 1)
        let tz = riyadh.timeZone
        let p = plan(options(riyadh, prayers: true, reading: true, night: nil), now: at(day, 10, 0, tz), budget: nil)
        XCTAssertFalse(p.contains { $0.kind == .reopen })
        XCTAssertEqual(prayerDays(p, tz), Set((0..<7).map { day.adding(days: $0) }))
    }

    func testATinyBudgetStillEndsWithTheNotice() {
        let day = DayKey(year: 2027, month: 7, day: 1)
        let tz = riyadh.timeZone
        let p = plan(options(riyadh, prayers: true, reading: true, night: nil), now: at(day, 10, 0, tz), budget: 10)
        XCTAssertEqual(p.count, 10)
        XCTAssertEqual(p.last?.kind, .reopen)
        XCTAssertEqual(plan(options(riyadh, prayers: true, reading: true, night: nil), now: at(day, 10, 0, tz), budget: 0), [])
    }
}
