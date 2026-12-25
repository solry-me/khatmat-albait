import XCTest
@testable import WirdCore

/// Prayer reminders fill the room iOS leaves past the week of nudges, and a last notice asks for the app to be opened
/// so they carry on.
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
                                // The nights of the last ten may run on past what comes every day.
                                let daily = p.filter { if case .night = $0.kind { return false } else { return true } }
                                if prayers {
                                    XCTAssertEqual(notices.count, 1, label)
                                    let lastPrayer = p.filter(isPrayer).map(\.date).max()
                                    XCTAssertNotNil(lastPrayer, label)
                                    if let notice = notices.first, let lastPrayer {
                                        XCTAssertGreaterThan(notice.date, lastPrayer, label)
                                        XCTAssertEqual(notice.date, daily.map(\.date).max(), label)
                                    }
                                    // More than the old week of prayers.
                                    XCTAssertGreaterThanOrEqual(prayerDays(p, tz).count, 8, label)
                                } else {
                                    XCTAssertEqual(notices.count, reading ? 1 : 0, label)
                                    if let notice = notices.first { XCTAssertEqual(notice.date, daily.map(\.date).max(), label) }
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
        // Past the week the prayers go on, without pages.
        XCTAssertTrue(withReading.contains { $0.id == "prayer-\(day.adding(days: 6))-isha" && $0.kind != .prayer(.isha, pages: 0) })
        XCTAssertTrue(withReading.contains { $0.id == "prayer-\(day.adding(days: 7))-isha" && $0.kind == .prayer(.isha, pages: 0) })
    }

    func testReadingRemindersStopAWeekAfterTheAppWasLastOpened() throws {
        // iOS ran the app every other night, and each time the week began again: six reminders a day for seven weeks to
        // someone who had never come back.
        let tz = riyadh.timeZone, opened = DayKey(year: 2027, month: 6, day: 25)
        var o = options(riyadh, prayers: true, reading: true, night: nil)
        o.openedOn = opened
        for later in 0..<20 {
            let today = opened.adding(days: later), p = plan(o, now: at(today, 3, 0, tz)), label = "\(later) days later"
            let asked = Set((0..<7).map { opened.adding(days: $0) }.filter { $0 >= today })
            XCTAssertEqual(Set(p.filter { $0.kind == .wird }.compactMap(\.day)), asked, label)
            for r in p where r.day ?? today >= today {
                guard case let .prayer(_, pages) = r.kind else { continue }
                XCTAssertEqual(pages > 0, asked.contains(r.day!), "\(label) \(r.id)")
            }
            // The prayers' own reminders go on as far as there is room, and end with the notice.
            XCTAssertGreaterThanOrEqual(prayerDays(p, tz).count, 9, label)
            XCTAssertEqual(p.last?.kind, .reopen, label)
        }
        // Opened again, it is a week from then; and as before when no opening is known (an older save).
        for known in [opened.adding(days: 12), nil] {
            o.openedOn = known
            XCTAssertEqual(plan(o, now: at(opened.adding(days: 12), 9, 0, tz)).filter { $0.kind == .wird }.count, 7)
        }
        // The line before Ramadan doesn't wait for an opening.
        o.openedOn = DayKey(year: 2027, month: 1, day: 1)
        o.scheduledGoal = .khatmah(count: 1, start: DayKey(year: 2027, month: 2, day: 8), end: DayKey(year: 2027, month: 3, day: 8))
        XCTAssertEqual(plan(o, now: at(DayKey(year: 2027, month: 1, day: 20), 3, 0, tz)).filter { $0.kind == .ramadanEve || $0.kind == .wird }.map(\.kind), [.ramadanEve])
    }

    func testTheNoticeAfterTheLastReadingReminderSurvivesARunInBetween() throws {
        // Only the reading reminders: iOS running the app after the week's last one, and before the notice, planned the
        // week without either.
        let tz = riyadh.timeZone, opened = DayKey(year: 2027, month: 6, day: 25)
        var o = options(riyadh, prayers: false, reading: true, night: nil)
        o.openedOn = opened
        let first = plan(o, now: at(opened, 12, 0, tz)), notice = try XCTUnwrap(first.last), last = try XCTUnwrap(first.last { $0.kind == .wird })
        XCTAssertEqual(notice.kind, .reopen)
        XCTAssertEqual(last.day, opened.adding(days: 6))
        XCTAssertEqual(plan(o, now: last.date.addingTimeInterval(60)), [notice])
        XCTAssertEqual(plan(o, now: notice.date), [])
        XCTAssertEqual(plan(o, now: at(opened.adding(days: 9), 3, 0, tz)), [])
        // Nothing was due by then: nothing to carry on.
        var done = WirdState(goal: .khatmah(count: 1, start: opened, end: opened.adding(days: 2)))
        for page in 1...604 { done.markRead(page: page, day: opened) }
        XCTAssertEqual(plan(o, now: at(opened.next, 3, 0, tz), state: done), [])
    }

    func testWithoutABudgetThePlanIsTheWeekAsBefore() {
        let day = DayKey(year: 2027, month: 7, day: 1)
        let tz = riyadh.timeZone
        let p = plan(options(riyadh, prayers: true, reading: true, night: nil), now: at(day, 10, 0, tz), budget: nil)
        XCTAssertFalse(p.contains { $0.kind == .reopen })
        XCTAssertEqual(prayerDays(p, tz), Set((0..<7).map { day.adding(days: $0) }))
    }

    func testEveryNightLeftOfTheLastTenIsPlannedHoweverLongTheAppStaysClosed() {
        // Last opened at 22:00 on the 1st, 10th, 18th and 25th of Ramadan 1448 (29 days), then never again:
        // at a week ahead, the 18th stopped at night 25 and the 27th was never announced.
        let tz = riyadh.timeZone
        for (opened, first) in [(1, 21), (10, 21), (18, 21), (25, 26)] {
            let day = DayKey(year: 2027, month: 2, day: 7).adding(days: opened)
            for prayers in [true, false] {
                for reading in [true, false] {
                    let p = plan(options(riyadh, prayers: prayers, reading: reading, night: 150), now: at(day, 22, 0, tz),
                                 budget: ReminderPlanner.requestCap - 1)
                    let nights = p.compactMap { r -> Int? in if case let .night(n) = r.kind { return n } else { return nil } }
                    XCTAssertEqual(nights, Array(first...29), "opened on \(opened), prayers=\(prayers) reading=\(reading)")
                    XCTAssertLessThanOrEqual(p.count, ReminderPlanner.requestCap - 1)
                    // The nights leave the prayers at least the week they always had.
                    if prayers { XCTAssertGreaterThanOrEqual(prayerDays(p, tz).count, 8) }
                }
            }
        }
    }

    func testReadingRemindersAloneEndWithTheNotice() {
        // They stopped after a week without a word, with most of iOS's room unused.
        let day = DayKey(year: 2027, month: 7, day: 1)
        let tz = riyadh.timeZone
        let p = plan(options(riyadh, prayers: false, reading: true, night: nil), now: at(day, 10, 0, tz))
        XCTAssertEqual(p.filter { $0.kind == .wird }.count, 7)
        XCTAssertEqual(p.last?.kind, .reopen)
        XCTAssertEqual(p.last?.date, p.last { $0.kind == .wird }?.date.addingTimeInterval(ReminderPlanner.reopenDelay))
        // Only nights chosen: all of them are planned, so there is nothing to carry on.
        let nights = plan(options(riyadh, prayers: false, reading: false, night: 150), now: at(DayKey(year: 2027, month: 2, day: 20), 10, 0, tz))
        XCTAssertFalse(nights.isEmpty)
        XCTAssertFalse(nights.contains { $0.kind == .reopen })
    }

    func testNightsAloneArePlannedFromTheDayTheyAreTurnedOn() {
        // Only the night reminder, turned on up to six weeks before Ramadan, and the app never opened again:
        // nothing was planned past thirty days, and with no other reminder nothing said so.
        let tz = riyadh.timeZone
        for reading in [true, false] {
            for day in [DayKey(year: 2026, month: 12, day: 25), DayKey(year: 2027, month: 1, day: 25)] {
                let p = plan(options(riyadh, prayers: false, reading: reading, night: 150), now: at(day, 20, 0, tz))
                let nights = p.compactMap { r -> Int? in if case let .night(n) = r.kind { return n } else { return nil } }
                XCTAssertEqual(nights, Array(21...29), "\(day) reading=\(reading)")
            }
        }
        // Not next year's, eleven months after the app was last opened.
        XCTAssertEqual(plan(options(riyadh, prayers: false, reading: false, night: 150), now: at(DayKey(year: 2027, month: 3, day: 20), 20, 0, tz)), [])
    }

    func testTheNoticeNeverComesInTheMiddleOfTheNight() throws {
        // Half an hour after the last Isha's reminder is 00:03 in Dunedin at the end of January, and 00:50 in December.
        let dunedin = PrayerLocation(latitude: -45.88, longitude: 170.5, timeZoneID: "Pacific/Auckland", countryCode: "NZ", cityName: nil)
        for location in [dunedin, invercargill, riyadh] {
            let tz = location.timeZone
            var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
            for offset in stride(from: 0, to: 365, by: 5) {
                let first = DayKey(year: 2026, month: 12, day: 24).adding(days: offset)
                for prayers in [true, false] {
                    let p = plan(options(location, prayers: prayers, reading: true, night: nil), now: at(first, 12, 0, tz))
                    let notice = try XCTUnwrap(p.first { $0.kind == .reopen }).date, hour = cal.component(.hour, from: notice)
                    let last = try XCTUnwrap(p.filter { $0.kind != .reopen }.map(\.date).max())
                    let label = "\(location.latitude) \(first) prayers=\(prayers): \(hour)"
                    XCTAssertTrue((ReminderPlanner.reopenMorningHour..<ReminderPlanner.latestNudgeHour).contains(hour), label)
                    XCTAssertGreaterThan(notice, last, label)
                    XCTAssertLessThan(notice.timeIntervalSince(last), 12 * 3600, label)
                }
            }
        }
    }

    func testTheNoticeWaitsForTaraweehToo() throws {
        // Half an hour after Isha's reminder is fifty minutes after its adhan: 20:44 in Riyadh, in the middle of the prayer.
        let cairo = PrayerLocation(latitude: 30.04, longitude: 31.24, timeZoneID: "Africa/Cairo", countryCode: "EG", cityName: nil)
        for location in [riyadh, cairo] {
            let tz = location.timeZone, hijri = HijriCalendar(timeZone: tz)
            for offset in 0..<15 {
                let day = DayKey(year: 2027, month: 2, day: 1).adding(days: offset)
                var o = options(location, prayers: true, reading: true, night: nil)
                o.method = location.automaticMethod
                let notice = try XCTUnwrap(plan(o, now: at(day, 20, 0, tz)).first { $0.kind == .reopen }).date, evening = DayKey(notice, timeZone: tz)
                XCTAssertTrue(hijri.isRamadan(evening), "fixture: \(evening)")
                let t = try XCTUnwrap(PrayerCalculator.times(on: evening, at: location, method: o.method, inRamadan: true))
                XCTAssertEqual(notice.timeIntervalSince(t.isha), 2 * 3600, "\(location.timeZoneID) \(evening)")
            }
        }
    }

    func testTheEveningBeforeRamadanIsAnnouncedToWhoeverHasAKhatmahWaiting() throws {
        // Set up in January and not opened again, the app fell silent on 4 February and Ramadan began without a word.
        let tz = riyadh.timeZone, start = DayKey(year: 2027, month: 2, day: 8), eve = start.previous
        let isha = try XCTUnwrap(PrayerCalculator.times(on: eve, at: riyadh, method: .ummAlQura)).isha
        func lines(_ p: [PlannedReminder]) -> [PlannedReminder] { p.filter { $0.kind == .ramadanEve } }
        let waiting = WirdGoal.khatmah(count: 1, start: start, end: DayKey(year: 2027, month: 3, day: 8), deadline: .ramadan(year: 1448, extraDays: 0))
        for day in [DayKey(year: 2026, month: 12, day: 25), DayKey(year: 2027, month: 1, day: 25), DayKey(year: 2027, month: 2, day: 5), eve] {
            for prayers in [true, false] {
                for night in [nil, 150] as [Int?] {
                    let label = "\(day) prayers=\(prayers) night=\(String(describing: night))", now = at(day, 12, 0, tz)
                    var o = options(riyadh, prayers: prayers, reading: true, night: night)
                    XCTAssertEqual(lines(plan(o, now: now)), [], label)
                    o.scheduledGoal = waiting
                    let p = plan(o, now: now, budget: ReminderPlanner.requestCap - 1)
                    XCTAssertEqual(lines(p).map(\.date), [isha.addingTimeInterval(2 * 3600)], label)
                    XCTAssertLessThanOrEqual(p.count, ReminderPlanner.requestCap - 1, label)
                    XCTAssertEqual(Set(p.map(\.id)).count, p.count, label)
                    // In place of that evening's own; the ones before it stay.
                    XCTAssertFalse(p.contains { $0.id == "wird-\(eve)" }, label)
                    if day.next.next == eve { XCTAssertTrue(p.contains { $0.id == "wird-\(day)" }, label) }
                    // It comes once: over an open app it isn't shown, but waits in the phone's list. The nudge doesn't.
                    for r in p where !ReminderPlanner.showsOverOpenApp(r.id) {
                        XCTAssertEqual(ReminderPlanner.waitsInTheList(r.id), r.kind == .ramadanEve, r.id)
                    }
                    XCTAssertTrue(lines(p).allSatisfy { !ReminderPlanner.showsOverOpenApp($0.id) && ReminderPlanner.waitsInTheList($0.id) })
                    o.readingReminders = false
                    XCTAssertEqual(lines(plan(o, now: now)), [], label)
                }
            }
        }
        // The day's pages read, it still comes; once it has, or Ramadan has begun, it doesn't again.
        var o = options(riyadh, prayers: true, reading: true, night: nil)
        o.scheduledGoal = waiting
        var read = WirdState(goal: .daily(pages: 1))
        read.markRead(page: 1, day: eve)
        XCTAssertEqual(lines(plan(o, now: at(eve, 20, 0, tz), state: read)).count, 1)
        XCTAssertEqual(lines(plan(o, now: at(eve, 22, 0, tz))), [])
        XCTAssertEqual(lines(plan(o, now: at(start, 12, 0, tz))), [])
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
