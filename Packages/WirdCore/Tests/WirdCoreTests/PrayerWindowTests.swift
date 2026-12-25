import XCTest
@testable import WirdCore

/// The time kept for each prayer, a week ahead: what the lock at each prayer is told.
final class PrayerWindowTests: XCTestCase {
    private let london = PrayerLocation(latitude: 51.51, longitude: -0.13, timeZoneID: "Europe/London", countryCode: "GB", cityName: nil)
    private let dunedin = PrayerLocation(latitude: -45.87, longitude: 170.5, timeZoneID: "Pacific/Auckland", countryCode: "NZ", cityName: nil)
    private let oslo = PrayerLocation(latitude: 59.91, longitude: 10.75, timeZoneID: "Europe/Oslo", countryCode: "NO", cityName: nil)
    private let tromso = PrayerLocation(latitude: 69.65, longitude: 18.96, timeZoneID: "Europe/Oslo", countryCode: "NO", cityName: nil)

    private func options(_ place: PrayerLocation, atFajr: Bool = true) -> ReminderOptions {
        ReminderOptions(location: place, method: place.automaticMethod, hanafiAsr: false, prayerReminders: false,
                        splitAfterPrayers: true, readingSlots: Set(PrayerSlot.obligatory), scheduledGoal: nil, resetsAtFajr: atFajr)
    }
    private func hijri(_ place: PrayerLocation) -> HijriCalendar { HijriCalendar(timeZone: place.timeZone) }
    private func times(_ day: DayKey, _ place: PrayerLocation) -> PrayerTimesDay {
        PrayerCalculator.times(on: day, at: place, method: place.automaticMethod, inRamadan: hijri(place).isRamadan(day))!
    }
    private func windows(_ place: PrayerLocation, at now: Date, minutes: Int = 20, state: WirdState = WirdState(goal: .daily(pages: 5)),
                         atFajr: Bool = true) -> [PrayerWindow] {
        PrayerWindow.ahead(options(place, atFajr: atFajr), minutes: minutes, state: state, hijri: hijri(place), now: now)
    }
    private func noon(_ day: DayKey, _ place: PrayerLocation) -> Date { day.startDate(in: place.timeZone).addingTimeInterval(12 * 3600) }

    /// Five a day from each adhan, the phone's own week, none at sunrise; Friday's Dhuhr like any other.
    func testAWeekFromEachAdhan() {
        let day = DayKey(year: 2027, month: 1, day: 13), place = PrayerLocation.makkah        // a Wednesday
        let now = day.startDate(in: place.timeZone).addingTimeInterval(3600)
        let all = windows(place, at: now)
        XCTAssertEqual(all.count, 35)
        for (i, w) in all.enumerated() {
            let owner = day.adding(days: i / 5)
            XCTAssertEqual(w.slot, PrayerSlot.obligatory[i % 5])
            XCTAssertEqual(w.day, owner)
            XCTAssertEqual(w.start, times(owner, place).time(w.slot))
            XCTAssertEqual(w.end.timeIntervalSince(w.start), 20 * 60)
        }
        let friday = all.first { $0.day.weekday == DayKey.friday && $0.slot == .dhuhr }
        XCTAssertEqual(friday?.end.timeIntervalSince(friday!.start), 20 * 60)
        XCTAssertFalse(all.contains { w in w.start == times(w.day, place).sunrise })
        XCTAssertEqual(all.map(\.start), all.map(\.start).sorted())
    }

    func testAsLongAsThePauseButNeverUnderAQuarterOfAnHour() {
        let day = DayKey(year: 2027, month: 1, day: 13), place = PrayerLocation.makkah
        func length(_ minutes: Int) -> TimeInterval? {
            windows(place, at: noon(day, place), minutes: minutes).first { $0.slot == .asr }.map { $0.end.timeIntervalSince($0.start) }
        }
        XCTAssertEqual(length(45), 45 * 60)
        XCTAssertEqual(length(15), 15 * 60)
        XCTAssertEqual(length(5), 15 * 60)
        XCTAssertEqual(length(0), 15 * 60)
    }

    /// The one running now is there until its last second, and gone at it.
    func testTheRunningWindowStaysUntilItsEnd() {
        let day = DayKey(year: 2027, month: 1, day: 13), place = PrayerLocation.makkah, dhuhr = times(day, place).dhuhr
        XCTAssertEqual(windows(place, at: dhuhr).first?.start, dhuhr)
        XCTAssertEqual(windows(place, at: dhuhr.addingTimeInterval(20 * 60 - 1)).first?.start, dhuhr)
        XCTAssertEqual(windows(place, at: dhuhr.addingTimeInterval(20 * 60)).first?.slot, .asr)
    }

    func testATickedPrayerIsLeftOutOnItsOwnDayAlone() {
        let day = DayKey(year: 2027, month: 1, day: 13), place = PrayerLocation.makkah, dhuhr = times(day, place).dhuhr
        var state = WirdState(goal: .daily(pages: 5))
        state.togglePrayer(.dhuhr, day: day)
        let all = windows(place, at: dhuhr.addingTimeInterval(300), state: state)
        XCTAssertEqual(all.first?.slot, .asr)
        XCTAssertEqual(all.filter { $0.slot == .dhuhr }.first?.day, day.next)
        state.togglePrayer(.dhuhr, day: day)
        XCTAssertEqual(windows(place, at: dhuhr.addingTimeInterval(300), state: state).first?.slot, .dhuhr, "a tick taken back")
    }

    /// Dunedin's Isha in December comes close to midnight or after it: it is the evening's, before and after twelve.
    func testAcrossMidnight() throws {
        let evening = DayKey(year: 2026, month: 12, day: 26), isha = times(evening, dunedin).isha
        let after = max(isha, evening.next.startDate(in: dunedin.timeZone)).addingTimeInterval(60)
        XCTAssertEqual(DayKey(after, timeZone: dunedin.timeZone), evening.next)
        let running = try XCTUnwrap(windows(dunedin, at: after, minutes: 45).first)
        XCTAssertEqual(running.slot, .isha)
        XCTAssertEqual(running.day, evening)
        XCTAssertEqual(running.start, isha)
        var state = WirdState(goal: .daily(pages: 5))
        state.togglePrayer(.isha, day: evening)
        XCTAssertEqual(windows(dunedin, at: after, minutes: 45, state: state).first?.slot, .fajr)
    }

    /// Fajr's window goes no further than sunrise, a prayer's no further than the next one's adhan: but a quarter of an
    /// hour at least.
    func testItEndsWithThePrayersOwnTime() {
        for (place, month) in [(london, 6), (oslo, 6), (oslo, 12), (dunedin, 12)] {
            for d in 1...28 {
                let day = DayKey(year: 2027, month: month, day: d), t = times(day, place), next = times(day.next, place)
                let all = windows(place, at: day.startDate(in: place.timeZone), minutes: 45).filter { $0.day == day }
                for w in all {
                    let over = t.end(of: w.slot, nextFajr: next.fajr)!
                    let length = w.end.timeIntervalSince(w.start)
                    XCTAssertGreaterThanOrEqual(length, PrayerWindow.shortest)
                    XCTAssertLessThanOrEqual(length, 45 * 60)
                    if length > PrayerWindow.shortest { XCTAssertLessThanOrEqual(w.end, over, "\(day) \(w.slot)") }
                }
            }
        }
    }

    /// High in the north two prayers can stand minutes apart, or one never come at all: every window still begins at its
    /// own adhan, in order, and none is said of a prayer already over.
    func testWherePrayersStandCloseTogether() {
        var close = 0
        for place in [oslo, tromso] {
            for back in stride(from: 0, to: 365, by: 3) {
                let day = DayKey(year: 2027, month: 1, day: 1).adding(days: back)
                let all = windows(place, at: noon(day, place), minutes: 45)
                for (one, two) in zip(all, all.dropFirst()) {
                    XCTAssertLessThan(one.start, two.start, "\(day)")
                    if one.end > two.start {
                        close += 1
                        // Or, just after the polar night, the sun sets before Asr's time comes: that day has none, and
                        // Dhuhr's window goes on beside Maghrib's, which is the one said.
                        XCTAssertTrue(one.end.timeIntervalSince(one.start) == PrayerWindow.shortest
                                      || !all.contains { $0.day == one.day && $0.slot == .asr }, "\(day) \(one.slot)")
                    }
                }
                for w in all { XCTAssertGreaterThanOrEqual(w.end.timeIntervalSince(w.start), PrayerWindow.shortest) }
            }
        }
        XCTAssertGreaterThan(close, 0, "no two prayers close together were tried")
    }

    /// The clocks go forward in London on 28 March 2027: the windows are moments, and each is still at its adhan.
    func testWhenTheClocksChange() {
        let before = DayKey(year: 2027, month: 3, day: 27)
        let all = windows(london, at: noon(before, london))
        for w in all { XCTAssertEqual(w.start, times(w.day, london).time(w.slot)) }
        let dhuhr = all.filter { $0.slot == .dhuhr }.map(\.start)
        XCTAssertEqual(dhuhr[1].timeIntervalSince(dhuhr[0]), 86_400, accuracy: 120)
    }

    /// Another city: its own times, whatever the phone's clock says.
    func testAnotherCityHasItsOwn() {
        let now = noon(DayKey(year: 2027, month: 1, day: 13), .makkah)
        XCTAssertNotEqual(windows(.makkah, at: now).map(\.start), windows(london, at: now).map(\.start))
        XCTAssertEqual(windows(london, at: now).first { $0.slot == .asr }?.start, times(DayKey(now, timeZone: london.timeZone), london).asr)
    }

    /// «استراحة اليوم» rests from one reading day's beginning to the next: Fajr to Fajr, or midnight to midnight.
    func testADayOfRestHasNone() {
        let day = DayKey(year: 2027, month: 1, day: 13), place = PrayerLocation.makkah
        var state = WirdState(goal: .daily(pages: 5))
        state.pausedDays = [day]
        let now = day.startDate(in: place.timeZone).addingTimeInterval(3600)
        XCTAssertEqual(windows(place, at: now, state: state).first.map { [$0.slot.rawValue, $0.day.description] }, ["fajr", day.next.description])
        XCTAssertEqual(windows(place, at: now, state: state, atFajr: false).first?.day, day.next)
        // In Dunedin's December Isha after midnight is still that reading day's, or the next one's with the midnight reset.
        let evening = DayKey(year: 2026, month: 12, day: 26), isha = times(evening, dunedin).isha
        state.pausedDays = [evening]
        let atIsha = windows(dunedin, at: isha.addingTimeInterval(60), state: state).first
        XCTAssertEqual(atIsha?.slot, .fajr)
        let late = DayKey(isha, timeZone: dunedin.timeZone) != evening
        XCTAssertEqual(windows(dunedin, at: isha.addingTimeInterval(60), state: state, atFajr: false).first?.slot, late ? .isha : .fajr)
    }

    /// Eid's prayers are prayed like any day's.
    func testEidIsLikeAnyDay() {
        let place = PrayerLocation.makkah, moon = hijri(place)
        let eid = moon.ramadan(ofHijriYear: 1448)!.end.next
        XCTAssertTrue(moon.isEid(eid))
        XCTAssertEqual(windows(place, at: eid.startDate(in: place.timeZone)).filter { $0.day == eid }.count, 5)
    }
}
