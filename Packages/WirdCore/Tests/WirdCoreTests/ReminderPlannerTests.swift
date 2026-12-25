import XCTest
@testable import WirdCore

/// The reminder queue across prayer and reading-day boundaries.
final class ReminderPlannerTests: XCTestCase {
    let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil)
    let invercargill = PrayerLocation(latitude: -46.4132, longitude: 168.3538, timeZoneID: "Pacific/Auckland", countryCode: "NZ", cityName: nil)

    func options(_ location: PrayerLocation, _ method: PrayerMethod, fajrReset: Bool = true) -> ReminderOptions {
        ReminderOptions(location: location, method: method, hanafiAsr: false, prayerReminders: true,
                        splitAfterPrayers: true, readingSlots: Set(PrayerSlot.obligatory), scheduledGoal: nil,
                        resetsAtFajr: fajrReset)
    }

    func at(_ day: DayKey, _ hour: Int, _ minute: Int, _ tz: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day.startDate(in: tz))!
    }

    func place(_ lat: Double, _ lon: Double, _ tz: String, _ country: String) -> PrayerLocation {
        PrayerLocation(latitude: lat, longitude: lon, timeZoneID: tz, countryCode: country, cityName: nil)
    }

    func pages(_ r: PlannedReminder?) -> Int? {
        if case let .prayer(_, pages)? = r?.kind { return pages }
        return nil
    }

    func testEachPrayerReminderCarriesItsOwnDay() {
        // The reminder's button ticks that prayer on that day, even pressed after midnight.
        let day = DayKey(year: 2027, month: 2, day: 20)
        let tz = riyadh.timeZone
        let plan = ReminderPlanner.plan(options(riyadh, .ummAlQura), state: WirdState(goal: .daily(pages: 5)),
                                        hijri: HijriCalendar(timeZone: tz), now: at(day, 1, 0, tz), days: 2, budget: 60)
        let prayers = plan.filter { if case .prayer = $0.kind { return true } else { return false } }
        XCTAssertFalse(prayers.isEmpty)
        for reminder in prayers {
            guard case let .prayer(slot, _) = reminder.kind, let day = reminder.day else { return XCTFail(reminder.id) }
            XCTAssertEqual(reminder.id, "prayer-\(day)-\(slot.rawValue)")
        }
        XCTAssertTrue(plan.allSatisfy { r in r.day != nil || !r.id.hasPrefix("prayer-") })
    }

    func testScheduledRamadanRemindersStartFromAFreshRound() {
        // 300 warm-up pages must not shrink 1 Ramadan's reminders: activation starts a fresh round. With nothing read
        // yet, Isha's reminder asks for the whole day.
        let warm = DayKey(year: 2027, month: 2, day: 7)
        let start = warm.next
        let goal = WirdGoal.khatmah(count: 1, start: start, end: DayKey(year: 2027, month: 3, day: 8))
        var state = WirdState(goal: .daily(pages: 5))
        for page in 1...300 { state.markRead(page: page, day: warm) }
        var o = options(riyadh, .ummAlQura)
        o.scheduledGoal = goal
        let tz = riyadh.timeZone
        let plan = ReminderPlanner.plan(o, state: state, hijri: HijriCalendar(timeZone: tz), now: at(warm, 22, 0, tz), days: 3)
        let isha = plan.first { $0.id == "prayer-\(start)-isha" }
        XCTAssertNotNil(isha)
        XCTAssertEqual(pages(isha), WirdPlanner.target(for: goal, on: start, pagesReadBefore: 0))
    }

    func testLoweringGoalToPagesAlreadyReadLeavesOnlyPrayerAlerts() {
        let day = DayKey(year: 2027, month: 2, day: 20)
        var state = WirdState(goal: .daily(pages: 5))
        state.markRead(page: 1, day: day)
        state.markRead(page: 2, day: day)
        let tz = riyadh.timeZone
        func plan() -> [PlannedReminder] {
            ReminderPlanner.plan(options(riyadh, .ummAlQura), state: state, hijri: HijriCalendar(timeZone: tz),
                                 now: at(day, 12, 10, tz), days: 1)
        }
        XCTAssertTrue(plan().contains { $0.kind == .wird })
        state.setGoal(.daily(pages: 2), today: day)
        XCTAssertEqual(plan().map(\.kind), [.dhuhr, .asr, .maghrib, .isha].map { PlannedReminder.Kind.prayer($0, pages: 0) })
    }

    func testOnlyFutureSelectedAlertsIncludePagesStillOutstandingAtDelivery() {
        let day = DayKey(year: 2027, month: 2, day: 20)
        var state = WirdState(goal: .daily(pages: 20))
        for page in 1...19 { state.markRead(page: page, day: day) }
        let tz = riyadh.timeZone
        var o = options(riyadh, .ummAlQura)
        func amounts() -> [Int] {
            ReminderPlanner.plan(o, state: state, hijri: HijriCalendar(timeZone: tz),
                                 now: at(day, 17, 55, tz), days: 1).compactMap { pages($0) }
        }
        // If the last page is still unread at Isha, its alert also offers that page.
        XCTAssertEqual(amounts(), [1, 1])
        o.readingSlots = [.fajr, .isha]
        XCTAssertEqual(amounts(), [0, 1])
        state.togglePrayer(.isha, day: day)
        XCTAssertEqual(amounts(), [0])
    }

    func testIshaTileAndReminderShareAllRemainingPagesAcrossTheAlert() throws {
        let day = DayKey(year: 2027, month: 2, day: 20)
        let hijri = HijriCalendar(timeZone: riyadh.timeZone)
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: riyadh, method: .ummAlQura, inRamadan: true))
        var o = options(riyadh, .ummAlQura)
        for slots in [Set(PrayerSlot.obligatory), [.fajr, .isha]] {
            o.readingSlots = slots
            var state = WirdState(goal: .daily(pages: 21))
            func tiles(_ now: Date) -> [Int] {
                ReminderPlanner.prayerSplit(target: 21, remaining: 21 - (state.days[day]?.pages.count ?? 0),
                                             options: o, day: day, times: t, nextFajr: nil, now: now,
                                             prayed: state.days[day]?.prayers ?? [])
            }
            XCTAssertEqual(tiles(t.isha).last, 21)
            for page in 1...16 { state.markRead(page: page, day: day) }
            XCTAssertEqual(tiles(t.maghrib), slots.count == 5 ? [5, 4, 4, 3, 2] : [11, 0, 0, 0, 5])
            let before = tiles(t.isha)
            XCTAssertEqual(before, slots.count == 5 ? [5, 4, 4, 4, 5] : [11, 0, 0, 0, 5])
            let scheduled = ReminderPlanner.plan(o, state: state, hijri: hijri, now: t.maghrib, days: 1)
            let reminder = try XCTUnwrap(scheduled.first { $0.kind == .prayer(.isha, pages: 5) })
            XCTAssertEqual(tiles(reminder.date), before)
            state.togglePrayer(.isha, day: day)
            state.markRead(page: 17, day: day)
            let after = tiles(reminder.date.addingTimeInterval(1))
            XCTAssertEqual(after.last, 4)
            XCTAssertEqual(after.dropLast(), before.dropLast())
        }
    }

    func testExtraPagesFinishingPlanRemoveTomorrowReadingButKeepPrayers() {
        let day = DayKey(year: 2027, month: 3, day: 7)
        var state = WirdState(goal: .khatmah(count: 1, start: day.previous, end: day.next))
        for page in 1...600 { state.markRead(page: page, day: day.previous) }
        let tz = riyadh.timeZone
        func plan() -> [PlannedReminder] {
            ReminderPlanner.plan(options(riyadh, .ummAlQura), state: state, hijri: HijriCalendar(timeZone: tz),
                                 now: at(day, 21, 0, tz), days: 2)
        }
        for page in 601...602 { state.markRead(page: page, day: day) }
        XCTAssertTrue(plan().contains { $0.kind == .wird })
        for page in 603...604 { state.markRead(page: page, day: day) }
        XCTAssertEqual(plan().count, 5)
        XCTAssertTrue(plan().allSatisfy { pages($0) == 0 })
    }

    func testRepeatedPagesKeepRemindersAndPaperLeavesTodaysWirdUntouched() {
        let day = DayKey(year: 2027, month: 2, day: 20)
        let tz = riyadh.timeZone
        var state = WirdState(goal: .khatmah(count: 1, start: day.previous, end: day.next))
        for page in 1...600 { state.markRead(page: page, day: day.previous) }
        for page in 1...4 { state.markRead(page: page, day: day) }
        func plan() -> [PlannedReminder] {
            ReminderPlanner.plan(options(riyadh, .ummAlQura), state: state, hijri: HijriCalendar(timeZone: tz),
                                 now: at(day.next, 12, 0, tz), days: 2)
        }
        XCTAssertEqual(state.goalPagesRead, 604)
        XCTAssertTrue(plan().contains { $0.id == "wird-\(day.next)" })
        state.markRead(page: 604, day: day.next)
        XCTAssertEqual(state.confirmPaperReading(), .completedKhatmah(wirdAlsoCompleted: false))
        XCTAssertTrue(plan().contains { $0.id == "wird-\(day.next)" })
        XCTAssertFalse(plan().contains { $0.id == "wird-\(day.next.next)" })
    }

    func testPrayerAndReadingOptInsAreIndependent() {
        let day = DayKey(year: 2027, month: 2, day: 20)
        let tz = riyadh.timeZone
        var o = options(riyadh, .ummAlQura)
        func plan() -> [PlannedReminder] {
            ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: HijriCalendar(timeZone: tz),
                                 now: at(day, 4, 0, tz), days: 1)
        }
        o.readingReminders = false
        XCTAssertEqual(plan().count, 5)
        XCTAssertTrue(plan().allSatisfy { pages($0) == 0 })
        o.prayerReminders = false
        XCTAssertTrue(plan().isEmpty)
        o.readingReminders = true
        XCTAssertEqual(plan().map(\.kind), [.wird])
    }

    func testQiyamReminderFollowsNightNumberAcrossMidnightAndAdjustments() {
        let tz = riyadh.timeZone
        let evening = DayKey(year: 2027, month: 2, day: 27)
        var o = options(riyadh, .ummAlQura)
        o.prayerReminders = false
        o.readingReminders = false
        func plan(_ day: DayKey, hour: Int, adjustment: Int = 0) -> [PlannedReminder] {
            ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)),
                                 hijri: HijriCalendar(adjustment: adjustment, timeZone: tz),
                                 now: at(day, hour, 0, tz), days: 1)
        }
        XCTAssertTrue(plan(evening, hour: 21).isEmpty)
        o.nightReminderMinute = 150
        let expected = PlannedReminder(id: "night-1448-21", kind: .night(number: 21), date: at(evening.next, 2, 30, tz))
        XCTAssertEqual(plan(evening, hour: 21), [expected])
        XCTAssertEqual(plan(evening.next, hour: 0).first, expected)
        XCTAssertFalse(plan(evening.next, hour: 3).contains(expected))
        XCTAssertTrue(plan(evening.previous, hour: 21).isEmpty)
        XCTAssertEqual(plan(evening.previous, hour: 21, adjustment: 1).first?.date, at(evening, 2, 30, tz))
        o.nightReminderMinute = 22 * 60
        XCTAssertEqual(plan(evening, hour: 21).first?.date, at(evening, 22, 0, tz))
        o.nightReminderMinute = 12 * 60
        XCTAssertTrue(plan(evening, hour: 9).isEmpty)
    }

    func testMoonChoiceAddsOrRemovesNight30Reminder() throws {
        let tz = riyadh.timeZone
        var o = options(riyadh, .ummAlQura)
        o.nightReminderMinute = 150
        for year in [1447, 1448] {
            let base = HijriCalendar(timeZone: tz)
            let evening = try XCTUnwrap(base.ramadan(ofHijriYear: year)).start.adding(days: 28)
            for length in [29, 30] {
                let calendar = HijriCalendar(timeZone: tz, ramadanLength: [year: length])
                let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: calendar,
                                                now: at(evening, 21, 30, tz), days: 3)
                let nights = plan.filter { $0.id.hasPrefix("night-") }
                XCTAssertEqual(nights.map(\.kind), length == 30 ? [.night(number: 30)] : [])
            }
        }
    }

    func testLastNightExcludesEidAndFitsWithOtherRequestsAndTrial() {
        let tz = riyadh.timeZone
        var o = options(riyadh, .ummAlQura)
        o.nightReminderMinute = 150
        for year in [1447, 1448] {
            let hijri = HijriCalendar(timeZone: tz)
            let last = hijri.ramadan(ofHijriYear: year)!.end
            let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: hijri,
                                            now: at(last.adding(days: -5), 0, 1, tz))
            let nights = plan.filter { $0.id.hasPrefix("night-") }
            XCTAssertEqual(nights.last?.date, at(last, 2, 30, tz))
            XCTAssertEqual(nights.last?.kind, .night(number: hijri.date(for: last).day))
            XCTAssertEqual(nights.count, 6)
            XCTAssertEqual(Set(plan.map(\.id)).count, plan.count)
            XCTAssertLessThanOrEqual(plan.count + 1, 57)
        }
    }

    // H5: a prayer already logged is not announced, even right after a fresh rebuild.
    func testLoggedPrayerIsNotScheduled() {
        let day = DayKey(year: 2027, month: 2, day: 20)
        var state = WirdState(goal: .daily(pages: 5))
        state.togglePrayer(.fajr, day: day)
        let tz = riyadh.timeZone
        let plan = ReminderPlanner.plan(options(riyadh, .ummAlQura), state: state, hijri: HijriCalendar(timeZone: tz),
                                        now: at(day, 4, 0, tz))
        let ids = Set(plan.map(\.id))
        XCTAssertFalse(ids.contains("prayer-2027-02-20-fajr"))
        XCTAssertTrue(ids.contains("prayer-2027-02-20-dhuhr"))
        XCTAssertTrue(ids.contains("prayer-2027-02-21-fajr"))
    }

    // H2: just after midnight, yesterday's still-future Isha stays in the queue.
    func testMidnightRebuildKeepsYesterdaysIshaInInvercargill() throws {
        let tz = invercargill.timeZone
        let evening = DayKey(year: 2026, month: 12, day: 14)
        let times = try XCTUnwrap(PrayerCalculator.times(on: evening, at: invercargill, method: .muslimWorldLeague))
        let midnight = evening.next.startDate(in: tz)
        XCTAssertGreaterThan(times.isha, midnight, "fixture: Isha falls after midnight")
        let now = midnight.addingTimeInterval(60)
        let state = WirdState(goal: .daily(pages: 5))
        let hijri = HijriCalendar(timeZone: tz)

        // Midnight reset: the reading day already turned, so the Isha goes out plain and the
        // evening nudge for a day that has ended is dropped.
        let midnightPlan = ReminderPlanner.plan(options(invercargill, .muslimWorldLeague, fajrReset: false),
                                                state: state, hijri: hijri, now: now)
        let isha = try XCTUnwrap(midnightPlan.first { $0.id == "prayer-2026-12-14-isha" })
        XCTAssertGreaterThan(isha.date, now)
        XCTAssertEqual(pages(isha), 0)
        XCTAssertNil(midnightPlan.first { $0.id == "wird-2026-12-14" })
        XCTAssertNil(midnightPlan.first { $0.id == "prayer-2026-12-14-maghrib" && $0.date <= now })

        // After-Fajr reset: the night still belongs to the 14th's reading, pages and nudge included.
        let fajrPlan = ReminderPlanner.plan(options(invercargill, .muslimWorldLeague), state: state, hijri: hijri, now: now)
        XCTAssertEqual(pages(fajrPlan.first { $0.id == "prayer-2026-12-14-isha" }), 5)
        // The nudge doesn't wait for that Isha: it came at 23:00, and asked an hour earlier it is there.
        XCTAssertNil(fajrPlan.first { $0.id == "wird-2026-12-14" })
        for reset in [true, false] {
            let evening = ReminderPlanner.plan(options(invercargill, .muslimWorldLeague, fajrReset: reset), state: state,
                                               hijri: hijri, now: now.addingTimeInterval(-2 * 3600))
            XCTAssertEqual(evening.first { $0.id == "wird-2026-12-14" }?.date, at(DayKey(year: 2026, month: 12, day: 14), 23, 0, tz))
        }
    }

    /// Every day with pages due but Eid's three is nudged once, after Maghrib and inside its own reading day, in any
    /// season: an hour after Isha fell past midnight, so with the midnight reset it was dropped (Dunedin
    /// until 5 February, Oslo from 24 May), and with the Fajr reset it rang at 00:56.
    func testTheEveningNudgeComesEveryDayOfTheYear() {
        let places = [riyadh, invercargill, place(-45.88, 170.5, "Pacific/Auckland", "NZ"), place(59.91, 10.75, "Europe/Oslo", "NO"),
                      place(53.55, -113.49, "America/Edmonton", "CA"), place(65.01, 25.47, "Europe/Helsinki", "FI"),
                      place(64.15, -21.94, "Atlantic/Reykjavik", "IS"), place(69.65, 18.96, "Europe/Oslo", "NO"),
                      place(30.04, 31.24, "Africa/Cairo", "EG")]
        for location in places {
            let tz = location.timeZone, hijri = HijriCalendar(timeZone: tz)
            for reset in [true, false] {
                var o = options(location, location.automaticMethod, fajrReset: reset)
                o.prayerReminders = false
                let rule = ReadingDayRule(location: location, method: o.method, hijri: hijri, resetsAtFajr: reset)
                for offset in stride(from: 0, to: 365, by: 7) {
                    let first = DayKey(year: 2026, month: 12, day: 24).adding(days: offset)
                    let nudges = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: hijri, now: at(first, 12, 0, tz))
                    XCTAssertEqual(nudges.map(\.day), (0..<7).map { first.adding(days: $0) }.filter { !hijri.isEid($0) }, "\(location.timeZoneID) \(location.latitude) reset \(reset)")
                    for nudge in nudges {
                        let day = nudge.day!, label = "\(location.timeZoneID) \(location.latitude) \(day) reset \(reset)"
                        XCTAssertEqual(rule.day(at: nudge.date), day, label)
                        guard let t = PrayerCalculator.times(on: day, at: location, method: o.method, inRamadan: hijri.date(for: day).month == 9) else {
                            // No prayer times at all (Tromsø, 120 days a year): 21:00, not silence.
                            XCTAssertEqual(nudge.date, at(day, 21, 0, tz), label)
                            continue
                        }
                        XCTAssertLessThanOrEqual(nudge.date, max(t.isha.addingTimeInterval(3600), at(day, 23, 0, tz)), label)
                        if nudge.date <= t.maghrib { XCTAssertNotEqual(rule.day(at: t.maghrib.addingTimeInterval(600)), day, label) }
                    }
                }
            }
        }
        // Where Isha is early nothing moved: an hour after it.
        let day = DayKey(year: 2027, month: 1, day: 25)
        let isha = PrayerCalculator.times(on: day, at: riyadh, method: .ummAlQura)!.isha
        XCTAssertEqual(ReminderPlanner.plan(options(riyadh, .ummAlQura), state: WirdState(goal: .daily(pages: 5)), hijri: HijriCalendar(timeZone: riyadh.timeZone),
                                            now: at(day, 12, 0, riyadh.timeZone)).first { $0.kind == .wird }?.date, isha.addingTimeInterval(3600))
    }

    /// On Ramadan's nights Taraweeh follows Isha, and an hour after the adhan the nudge came in the middle of it, every
    /// night of the month. From the evening before 1 Ramadan to the 29th's, whose night may be the 30th.
    func testTheEveningNudgeWaitsForTaraweeh() throws {
        for location in [riyadh, place(30.04, 31.24, "Africa/Cairo", "EG"), place(51.5, -0.12, "Europe/London", "GB")] {
            let tz = location.timeZone, hijri = HijriCalendar(timeZone: tz)
            let ramadan = try XCTUnwrap(hijri.ramadan(ofHijriYear: 1448))
            func wait(_ day: DayKey) throws -> TimeInterval {
                let o = options(location, location.automaticMethod)
                let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: location, method: o.method, inRamadan: hijri.isRamadan(day)))
                let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: hijri, now: at(day, 12, 0, tz), days: 1)
                return try XCTUnwrap(plan.first { $0.kind == .wird }).date.timeIntervalSince(t.isha)
            }
            for offset in -1..<29 { XCTAssertEqual(try wait(ramadan.start.adding(days: offset)), 2 * 3600, "\(location.timeZoneID) \(offset)") }
            for day in [ramadan.start.adding(days: -2), ramadan.end.adding(days: 4)] { XCTAssertEqual(try wait(day), 3600, "\(location.timeZoneID) \(day)") }
        }
        // Where Isha is late it still stops at 23:00, clear of Isha's own reminder.
        let dunedin = place(-45.88, 170.5, "Pacific/Auckland", "NZ"), tz = dunedin.timeZone, day = DayKey(year: 2027, month: 3, day: 1)
        let plan = ReminderPlanner.plan(options(dunedin, dunedin.automaticMethod), state: WirdState(goal: .daily(pages: 5)),
                                        hijri: HijriCalendar(timeZone: tz), now: at(day, 12, 0, tz), days: 1)
        XCTAssertEqual(plan.first { $0.kind == .wird }?.date, at(day, 23, 0, tz))
    }

    /// The nudge stops at 23:00 and Isha's reminder comes 20 minutes after its adhan: in London in June they rang
    /// minutes apart, about the same pages. In Reykjavik it was Maghrib's, in the same minute.
    func testTheEveningNudgeNeverRingsWithAPrayersReminder() {
        let places = [riyadh, place(51.5, -0.12, "Europe/London", "GB"),
                      place(53.35, -6.26, "Europe/Dublin", "IE"), place(52.52, 13.4, "Europe/Berlin", "DE"),
                      place(59.91, 10.75, "Europe/Oslo", "NO"), place(64.15, -21.94, "Atlantic/Reykjavik", "IS"),
                      place(-45.88, 170.5, "Pacific/Auckland", "NZ"), place(53.55, -113.49, "America/Edmonton", "CA")]
        var clashes: [String] = []
        for location in places {
            let tz = location.timeZone, hijri = HijriCalendar(timeZone: tz)
            for reset in [true, false] {
                let o = options(location, location.automaticMethod, fajrReset: reset)
                for offset in stride(from: 0, to: 364, by: 7) {
                    let first = DayKey(year: 2027, month: 1, day: 1).adding(days: offset)
                    let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: hijri, now: at(first, 12, 0, tz))
                    let prayers = plan.filter { if case .prayer = $0.kind { return true } else { return false } }
                    for nudge in plan where nudge.kind == .wird {
                        for prayer in prayers where abs(prayer.date.timeIntervalSince(nudge.date)) < 15 * 60 {
                            clashes.append("\(location.timeZoneID) \(nudge.id) \(prayer.id) \(Int(prayer.date.timeIntervalSince(nudge.date)))s reset \(reset)")
                        }
                    }
                }
            }
        }
        XCTAssertTrue(clashes.isEmpty, "\(clashes.count): \(clashes.prefix(6)) … \(clashes.suffix(3))")
    }

    /// Rung, or ticked from its button, Isha's reminder leaves the nudge where it was: worked out again without it,
    /// the nudge went back to 23:00, already past, and the evening's pages were never asked for.
    func testTheNudgeStaysWhereItWasOnceIshasReminderHasRung() throws {
        let london = place(51.5, -0.12, "Europe/London", "GB"), tz = london.timeZone, day = DayKey(year: 2027, month: 6, day: 20)
        var state = WirdState(goal: .daily(pages: 5))
        func plan(_ now: Date) -> [PlannedReminder] {
            ReminderPlanner.plan(options(london, london.automaticMethod), state: state, hijri: HijriCalendar(timeZone: tz), now: now, days: 1)
        }
        let noon = plan(at(day, 12, 0, tz)), isha = try XCTUnwrap(noon.first { $0.id == "prayer-\(day)-isha" })
        let nudge = try XCTUnwrap(noon.first { $0.kind == .wird })
        XCTAssertGreaterThanOrEqual(nudge.date, isha.date.addingTimeInterval(ReminderPlanner.nudgeGap))
        state.togglePrayer(.isha, day: day)
        XCTAssertEqual(plan(isha.date.addingTimeInterval(60)).first { $0.kind == .wird }, nudge)
    }

    /// Someone who hadn't opened the app all Ramadan read «وبعدها ٦٠٤ صفحات للقراءة» at Isha on the 29th. A day past twice
    /// the plan's own pace leaves the number out of the prayers' reminders; the evening's, which has none, still comes.
    func testANumberNoOneCouldReadIsLeftOut() throws {
        let tz = riyadh.timeZone, hijri = HijriCalendar(timeZone: tz)
        let start = DayKey(year: 2027, month: 2, day: 8), end = DayKey(year: 2027, month: 3, day: 8)
        func amounts(_ goal: WirdGoal, on day: DayKey) -> (pages: [Int], nudge: Bool) {
            let plan = ReminderPlanner.plan(options(riyadh, .ummAlQura), state: WirdState(goal: goal), hijri: hijri, now: at(day, 4, 0, tz), days: 1)
            return (plan.compactMap { pages($0) }, plan.contains { $0.kind == .wird })
        }
        let ramadan = WirdGoal.khatmah(count: 1, start: start, end: end)
        var named = 0
        for offset in 0..<29 {
            let day = start.adding(days: offset), target = WirdPlanner.target(for: ramadan, on: day, pagesReadBefore: 0)
            let (pages, nudge) = amounts(ramadan, on: day)
            XCTAssertEqual(pages.count, 5, "\(day)")
            XCTAssertEqual(pages.last, target <= 42 ? target : 0, "\(day): \(target) pages")
            XCTAssertEqual(pages.contains { $0 > 0 }, target <= 42, "\(day)")
            XCTAssertTrue(nudge, "\(day)")
            if target <= 42 { named += 1 }
        }
        XCTAssertEqual(named, 15)
        // As many pages, but chosen: a khatmah begun with two days left, or sixty pages a day.
        XCTAssertEqual(amounts(.khatmah(count: 1, start: end.previous, end: end), on: end.previous).pages.last, 302)
        XCTAssertEqual(amounts(.daily(pages: 60), on: end).pages.last, 60)
    }

    /// Leftover pages were asked for five times on the morning and day of Eid, and again that evening. Its three days have
    /// the prayers alone.
    func testNothingAsksForPagesOnEid() throws {
        let tz = riyadh.timeZone, eve = DayKey(year: 2027, month: 3, day: 8)
        let goal = WirdGoal.khatmah(count: 1, start: DayKey(year: 2027, month: 2, day: 8), end: eve)
        var state = WirdState(goal: goal)
        for page in 1...580 { state.markRead(page: page, day: eve.previous) }
        for length in [29, 30] {
            let eid = eve.adding(days: length - 28)
            let hijri = HijriCalendar(timeZone: tz, ramadanLength: [1448: length])
            for kept in [goal, .daily(pages: 5)] {
                state.goal = kept
                let plan = ReminderPlanner.plan(options(riyadh, .ummAlQura), state: state, hijri: hijri, now: at(eve, 4, 0, tz), budget: 60)
                for offset in 0..<7 {
                    let day = eve.adding(days: offset), quiet = (eid...eid.adding(days: 2)).contains(day)
                    let prayers = plan.filter { $0.day == day }.compactMap { pages($0) }
                    XCTAssertEqual(prayers.count, 5, "\(length) \(day)")
                    XCTAssertEqual(prayers.allSatisfy { $0 == 0 }, quiet, "\(length) \(day) \(prayers)")
                    XCTAssertEqual(plan.contains { $0.id == "wird-\(day)" }, !quiet, "\(length) \(day)")
                }
            }
        }
    }

    /// Twenty minutes after Friday's adhan is the khutbah: Dhuhr's reminder rang in it. That one alone comes quietly, at
    /// the same minute as ever.
    func testFridaysDhuhrComesQuietly() {
        let tz = riyadh.timeZone, monday = DayKey(year: 2027, month: 2, day: 1)
        var o = options(riyadh, .ummAlQura)
        o.nightReminderMinute = 150
        let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: HijriCalendar(timeZone: tz), now: at(monday, 4, 0, tz), budget: 60)
        XCTAssertEqual(plan.filter(\.quiet).map(\.id), ["prayer-2027-02-05-dhuhr"])
        for day in [monday, DayKey(year: 2027, month: 2, day: 5)] {
            let dhuhr = PrayerCalculator.times(on: day, at: riyadh, method: .ummAlQura)!.dhuhr
            XCTAssertEqual(plan.first { $0.id == "prayer-\(day)-dhuhr" }?.date, dhuhr.addingTimeInterval(20 * 60))
        }
    }

    /// It asks for the app to be opened. With the app open it came over the very pages it asks for, every night to someone
    /// who reads after Taraweeh. A prayer's reminder still comes.
    func testOnlyTheEveningNudgeStaysAwayFromAnOpenApp() {
        let tz = riyadh.timeZone, day = DayKey(year: 2027, month: 2, day: 27)
        var o = options(riyadh, .ummAlQura)
        o.nightReminderMinute = 150
        let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: HijriCalendar(timeZone: tz), now: at(day, 12, 0, tz), budget: 60)
        XCTAssertTrue(plan.contains { $0.kind == .wird } && plan.contains { $0.kind == .reopen })
        for r in plan { XCTAssertEqual(ReminderPlanner.showsOverOpenApp(r.id), r.kind != .wird, r.id) }
        XCTAssertTrue(ReminderPlanner.showsOverOpenApp("trial-reminder") && ReminderPlanner.showsOverOpenApp("finished-house-1"))
    }

    /// Begun at 01:30 after Taraweeh, the free week had its notice at 01:30 too. Out of the night it goes to the evening
    /// before, never later: Apple wants a day's warning to cancel.
    func testTheFreeWeeksNoticeNeverComesInTheNight() {
        let tz = riyadh.timeZone, day = DayKey(year: 2027, month: 2, day: 16)
        func notice(_ hour: Int, _ minute: Int) -> Date { ReminderPlanner.trialNotice(ends: at(day.adding(days: 2), hour, minute, tz), in: tz) }
        for (hour, minute) in [(9, 0), (13, 20), (21, 59)] { XCTAssertEqual(notice(hour, minute), at(day, hour, minute, tz)) }
        for (hour, minute) in [(22, 0), (23, 59)] { XCTAssertEqual(notice(hour, minute), at(day, 20, 0, tz)) }
        for (hour, minute) in [(0, 0), (1, 30), (8, 59)] { XCTAssertEqual(notice(hour, minute), at(day.previous, 20, 0, tz)) }
        // Over a clock change as well.
        let london = TimeZone(identifier: "Europe/London")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = london
        for hour in 0..<96 {
            let ends = DayKey(year: 2027, month: 3, day: 27).startDate(in: london).addingTimeInterval(Double(hour) * 3600)
            let ahead = ends.timeIntervalSince(ReminderPlanner.trialNotice(ends: ends, in: london)) / 3600
            XCTAssertTrue((48...62).contains(ahead), "\(hour): \(ahead)")
            XCTAssertTrue((9..<22).contains(cal.component(.hour, from: ReminderPlanner.trialNotice(ends: ends, in: london))), "\(hour)")
        }
    }

    /// iOS is handed date parts, and a phone set to Saudi Arabia counts in Umm al-Qura's years.
    func testTheTriggerNamesItsCalendar() {
        let tz = riyadh.timeZone
        let date = at(DayKey(year: 2027, month: 2, day: 8), 18, 0, tz)
        let parts = ReminderPlanner.triggerComponents(for: date, timeZone: tz)
        XCTAssertEqual(parts.calendar?.identifier, .gregorian)
        XCTAssertEqual(parts.timeZone, tz)
        XCTAssertEqual(parts.date, date)
        XCTAssertEqual([parts.year, parts.month, parts.day, parts.hour, parts.minute], [2027, 2, 8, 18, 0])
        // The same parts read by that phone's own calendar are more than five centuries away.
        let phone = Locale(identifier: "ar_SA").calendar
        XCTAssertEqual(phone.identifier, .islamicUmmAlQura)
        var bare = parts
        bare.calendar = nil
        XCTAssertGreaterThan(phone.date(from: bare) ?? .distantPast, date.addingTimeInterval(500 * 365 * 86_400))
    }

    func testPlanHasNoPastRequestsAndFitsTheBudget() {
        let tz = riyadh.timeZone
        let now = at(DayKey(year: 2027, month: 2, day: 8), 5, 15, tz)
        let plan = ReminderPlanner.plan(options(riyadh, .ummAlQura), state: WirdState(goal: .daily(pages: 20)),
                                        hijri: HijriCalendar(timeZone: tz), now: now)
        XCTAssertTrue(plan.allSatisfy { $0.date > now })
        XCTAssertEqual(Set(plan.map(\.id)).count, plan.count)
        XCTAssertLessThanOrEqual(plan.count + 1, 60)
    }
}

/// H3: a reminder never lands after its prayer's time has ended.
final class PrayerWindowReminderTests: XCTestCase {
    let oulu = PrayerLocation(latitude: 65.0121, longitude: 25.4651, timeZoneID: "Europe/Helsinki", countryCode: "FI", cityName: nil)
    let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil)

    func testShortFajrInOuluIsAnnouncedBeforeSunrise() throws {
        let day = DayKey(year: 2027, month: 6, day: 21)
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: oulu, method: .muslimWorldLeague))
        XCTAssertLessThan(t.sunrise.timeIntervalSince(t.fajr), 40 * 60, "fixture: Fajr shorter than the delay")
        let fire = try XCTUnwrap(t.reminder(for: .fajr, delay: 40 * 60, nextFajr: nil))
        XCTAssertGreaterThanOrEqual(fire, t.fajr)
        XCTAssertLessThan(fire, t.sunrise)
        XCTAssertEqual(t.current(at: fire), .fajr)
    }

    func testOuluIshaUnderUmmAlQuraIsAnnouncedBeforeNextFajr() throws {
        let day = DayKey(year: 2027, month: 6, day: 10)
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: oulu, method: .ummAlQura))
        let next = try XCTUnwrap(PrayerCalculator.times(on: day.next, at: oulu, method: .ummAlQura))
        let fire = try XCTUnwrap(t.reminder(for: .isha, delay: 20 * 60, nextFajr: next.fajr))
        XCTAssertGreaterThanOrEqual(fire, t.isha)
        XCTAssertLessThan(fire, next.fajr)
        // Through the planner too, every prayer reminder sits inside its own prayer's time.
        let tz = oulu.timeZone
        let options = ReminderOptions(location: oulu, method: .ummAlQura, hanafiAsr: false, prayerReminders: true,
                                      splitAfterPrayers: true, readingSlots: Set(PrayerSlot.obligatory),
                                      scheduledGoal: nil, resetsAtFajr: true)
        let plan = ReminderPlanner.plan(options, state: WirdState(goal: .daily(pages: 5)),
                                        hijri: HijriCalendar(timeZone: tz), now: day.startDate(in: tz))
        for r in plan {
            guard case let .prayer(slot, _) = r.kind else { continue }
            let owner = try XCTUnwrap(DayKey(string: String(r.id.dropFirst("prayer-".count).prefix(10))))
            let times = try XCTUnwrap(PrayerCalculator.times(on: owner, at: oulu, method: .ummAlQura))
            let nextFajr = PrayerCalculator.times(on: owner.next, at: oulu, method: .ummAlQura)?.fajr
            let end = try XCTUnwrap(times.end(of: slot, nextFajr: nextFajr))
            XCTAssertLessThan(r.date, end, r.id)
        }
    }

    func testIshaStartingAfterFajrHasNoReminderWindow() throws {
        // Farther north, Umm al-Qura's fixed 90 minutes can exceed the whole night.
        let coast = PrayerLocation(latitude: 65.32, longitude: 25.38, timeZoneID: "Europe/Helsinki", countryCode: "FI", cityName: nil)
        let day = DayKey(year: 2027, month: 6, day: 20)
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: coast, method: .ummAlQura))
        let next = try XCTUnwrap(PrayerCalculator.times(on: day.next, at: coast, method: .ummAlQura))
        XCTAssertGreaterThanOrEqual(t.isha, next.fajr)
        XCTAssertNil(t.reminder(for: .isha, delay: 20 * 60, nextFajr: next.fajr))
        XCTAssertNil(t.reminder(for: .isha, delay: 20 * 60, nextFajr: t.isha))
    }

    func testOrdinaryDayKeepsTheSpaceAfterTheAdhan() throws {
        let t = try XCTUnwrap(PrayerCalculator.times(on: DayKey(year: 2027, month: 2, day: 20), at: riyadh, method: .ummAlQura))
        XCTAssertEqual(t.reminder(for: .dhuhr, delay: 20 * 60, nextFajr: nil), t.dhuhr.addingTimeInterval(20 * 60))
        XCTAssertEqual(t.reminder(for: .maghrib, delay: 10 * 60, nextFajr: nil), t.maghrib.addingTimeInterval(10 * 60))
    }
}

/// H7: every daily target can actually be recorded.
final class AttainableTargetTests: XCTestCase {
    func testTwoKhatmahsOnTheLastDayAskForOneMushafAndCanBeCompleted() {
        let last = DayKey(year: 2027, month: 3, day: 8)
        let goal = WirdGoal.khatmah(count: 2, start: last, end: last)
        XCTAssertEqual(WirdPlanner.target(for: goal, on: last, pagesReadBefore: 0), Quran.pageCount)
        var state = WirdState(goal: .daily(pages: 5))
        state.setGoal(goal, today: last)
        var result = MarkResult.counted
        for page in 1...Quran.pageCount { result = state.markRead(page: page, day: last) }
        XCTAssertEqual(result, .completedKhatmah(wirdAlsoCompleted: true))
        XCTAssertTrue(state.days[last]?.isComplete == true)
        // The second khatmah carries on the next day, still within one mushaf.
        let next = WirdPlanner.target(for: goal, on: last.next, pagesReadBefore: Quran.pageCount)
        XCTAssertEqual(next, Quran.pageCount)
    }

    func testOptionsOfferOnlyWhatTheDaysCanHold() {
        XCTAssertEqual(WirdPlanner.maxKhatmahs(days: 1), 1)
        XCTAssertEqual(WirdPlanner.maxKhatmahs(days: 2), 2)
        XCTAssertEqual(WirdPlanner.maxKhatmahs(days: 29), 3)
    }

    func testOverCapacityRecordSavedEarlierIsBroughtWithinReach() throws {
        let day = DayKey(year: 2027, month: 3, day: 8)
        var state = WirdState(goal: .khatmah(count: 2, start: day, end: day))
        var old = DayRecord(target: 1208)
        old.pages = [1, 2]
        state.days[day] = old
        XCTAssertEqual(state.record(for: day).target, Quran.pageCount)
        XCTAssertEqual(state.days[day]?.pages, [1, 2])
    }
}

/// H4: west longitudes with a clock east of UTC get their own day's prayers.
final class DateLineTests: XCTestCase {
    let chatham = PrayerLocation(latitude: -43.95, longitude: -176.55, timeZoneID: "Pacific/Chatham", countryCode: "NZ", cityName: nil)
    let apia = PrayerLocation(latitude: -13.8333, longitude: -171.75, timeZoneID: "Pacific/Apia", countryCode: "WS", cityName: nil)
    let invercargill = PrayerLocation(latitude: -46.4132, longitude: 168.3538, timeZoneID: "Pacific/Auckland", countryCode: "NZ", cityName: nil)
    let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: nil)

    func assertOnLocalDay(_ location: PrayerLocation, _ day: DayKey, _ method: PrayerMethod = .muslimWorldLeague,
                          file: StaticString = #filePath, line: UInt = #line) throws {
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: location, method: method), file: file, line: line)
        let tz = location.timeZone
        for (name, date) in [("fajr", t.fajr), ("sunrise", t.sunrise), ("dhuhr", t.dhuhr), ("asr", t.asr), ("maghrib", t.maghrib)] {
            XCTAssertEqual(DayKey(date, timeZone: tz), day, "\(location.timeZoneID) \(name)", file: file, line: line)
        }
        XCTAssertLessThan(t.fajr, t.sunrise, file: file, line: line)
        XCTAssertLessThan(t.maghrib, t.isha, file: file, line: line)
    }

    func testChathamGetsItsOwnDay() throws {
        let day = DayKey(year: 2027, month: 2, day: 8)
        try assertOnLocalDay(chatham, day)
        // At 14:00 on the 8th, Fajr has passed and Dhuhr has come: the day's prayers are under way.
        let t = try XCTUnwrap(PrayerCalculator.times(on: day, at: chatham, method: .muslimWorldLeague))
        var cal = Calendar(identifier: .gregorian); cal.timeZone = chatham.timeZone
        let two = cal.date(bySettingHour: 14, minute: 0, second: 0, of: day.startDate(in: chatham.timeZone))!
        XCTAssertLessThan(t.fajr, two)
        XCTAssertEqual(t.nightDay(at: two, timeZone: chatham.timeZone), day)
        XCTAssertEqual(t.current(at: two), .dhuhr)
    }

    func testApiaGetsItsOwnDay() throws {
        for day in [DayKey(year: 2027, month: 2, day: 8), DayKey(year: 2027, month: 7, day: 1)] {
            try assertOnLocalDay(apia, day)
        }
    }

    func testOrdinaryLongitudesAreUnchanged() throws {
        try assertOnLocalDay(invercargill, DayKey(year: 2026, month: 6, day: 21))
        try assertOnLocalDay(riyadh, DayKey(year: 2027, month: 2, day: 20), .ummAlQura)
    }
}

final class PrayerLocationTests: XCTestCase {
    func testPrayerCoordinatesRoundBeforeStorageIncludingOlderSaves() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Pacific/Auckland"))
        let fix = try XCTUnwrap(PrayerLocation.deviceFix(latitude: -45.8767, longitude: 170.5028,
                                                     zone: zone, countryCode: "NZ", cityName: "Dunedin"))
        XCTAssertEqual(fix.latitude, -45.88)
        XCTAssertEqual(fix.longitude, 170.50)
        XCTAssertEqual(fix.roundedForStorage, fix)
        let old = PrayerLocation(latitude: -45.8767, longitude: 170.5028, timeZoneID: zone.identifier,
                                 countryCode: "NZ", cityName: "Dunedin").roundedForStorage
        XCTAssertEqual(old.latitude, fix.latitude)
        XCTAssertEqual(old.longitude, fix.longitude)
        XCTAssertNil(old.deviceDerived)
        XCTAssertEqual(old.cityName, fix.cityName)
    }

    /// Living in Riyadh with the clock left on Cairo's.
    func testAPhoneKeptOnAnotherZoneIsAskedOnlyWhenItsZoneChanges() throws {
        func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }
        let fix = try XCTUnwrap(PrayerLocation.deviceFix(latitude: 24.71, longitude: 46.68, zone: zone("Asia/Riyadh"),
                                                         countryCode: "SA", cityName: "الرياض", deviceZone: zone("Africa/Cairo")))
        let saved = try JSONDecoder().decode(PrayerLocation.self, from: JSONEncoder().encode(fix))
        XCTAssertFalse(saved.needsRefresh(in: zone("Africa/Cairo")), "located a moment ago, on this phone")
        XCTAssertFalse(saved.needsRefresh(in: zone("Asia/Riyadh")), "the clock put right")
        XCTAssertTrue(saved.needsRefresh(in: zone("Europe/London")))
        // Located before the phone's own zone was kept: asked once, and the next fix keeps it.
        var older = saved
        older.deviceZoneID = nil
        XCTAssertTrue(older.needsRefresh(in: zone("Africa/Cairo")))
    }

    /// Jeddah's sunset is nearly half an hour before Istanbul's in February: «حان وقت صلاة المغرب» rang there while the
    /// fast still had a quarter of an hour to go. Until the city is changed the reminders say whose time it is.
    func testRemindersNameTheCityOnceThePhoneHasLeftIt() throws {
        func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }
        var jeddah = try XCTUnwrap(PrayerLocation.deviceFix(latitude: 21.54, longitude: 39.17, zone: zone("Asia/Riyadh"),
                                                            countryCode: "SA", cityName: "جدة", deviceZone: zone("Asia/Riyadh")))
        XCTAssertNil(jeddah.nameWhenAway(in: zone("Asia/Riyadh")))
        XCTAssertEqual(jeddah.nameWhenAway(in: zone("Europe/Istanbul")), "جدة")
        // Chosen from the list, it is wherever its reader wants it; with no name there is nothing to say.
        jeddah.cityName = nil
        XCTAssertNil(jeddah.nameWhenAway(in: zone("Europe/Istanbul")))
        XCTAssertNil(PrayerLocation.makkah.nameWhenAway(in: zone("Europe/Istanbul")))
    }

    /// Opened in Istanbul, the app looks for the city itself, once: what it finds ends the asking, and what it doesn't
    /// find, or a city chosen by hand meanwhile, leaves everything as it was.
    func testTheCityFollowsThePhoneOnceItHasTravelled() throws {
        func zone(_ id: String) -> TimeZone { TimeZone(identifier: id)! }
        func fix(_ lat: Double, _ lon: Double, _ id: String, _ country: String, _ name: String) throws -> PrayerLocation {
            try XCTUnwrap(PrayerLocation.deviceFix(latitude: lat, longitude: lon, zone: zone(id), countryCode: country, cityName: name, deviceZone: zone(id)))
        }
        let jeddah = try fix(21.54, 39.17, "Asia/Riyadh", "SA", "جدة"), istanbul = try fix(41.01, 28.97, "Europe/Istanbul", "TR", "إسطنبول")
        var settings = AppSettings()
        settings.location = jeddah
        XCTAssertNil(settings.cityLeftBehind(in: zone("Asia/Riyadh")), "at home")
        let left = try XCTUnwrap(settings.cityLeftBehind(in: zone("Europe/Istanbul")))
        settings.follow(nil, from: left)
        XCTAssertEqual(settings.location, jeddah, "not found")
        XCTAssertEqual(settings.location?.nameWhenAway(in: zone("Europe/Istanbul")), "جدة")
        settings.follow(istanbul, from: left)
        XCTAssertEqual(settings.location, istanbul)
        XCTAssertNil(settings.cityLeftBehind(in: zone("Europe/Istanbul")), "once")
        XCTAssertNil(settings.location?.nameWhenAway(in: zone("Europe/Istanbul")))
        // Chosen from the list while the phone was looking, or before the journey: it stays.
        settings.location = .makkah
        settings.follow(istanbul, from: left)
        XCTAssertEqual(settings.location, .makkah)
        XCTAssertNil(settings.cityLeftBehind(in: zone("Europe/Istanbul")))
    }

    func testOnlyVerifiedDeviceLocationsOfferTravelRefresh() throws {
        let london = try XCTUnwrap(TimeZone(identifier: "Europe/London"))
        let city = PrayerLocation.makkah
        XCTAssertEqual(city.automaticMethod, .ummAlQura)
        XCTAssertFalse(city.needsRefresh(in: london))
        func locate(_ zone: TimeZone?, _ country: String?) -> PrayerLocation? {
            PrayerLocation.deviceFix(latitude: city.latitude, longitude: city.longitude, zone: zone,
                                     countryCode: country, cityName: nil)
        }
        XCTAssertNil(locate(nil, "SA"))
        XCTAssertNil(locate(city.timeZone, nil))
        let fix = try XCTUnwrap(locate(city.timeZone, "SA"))
        let saved = try JSONDecoder().decode(PrayerLocation.self, from: JSONEncoder().encode(fix))
        XCTAssertTrue(saved.needsRefresh(in: london))
        XCTAssertFalse(saved.needsRefresh(in: city.timeZone))
        XCTAssertEqual(saved.automaticMethod, .ummAlQura)
    }
}
