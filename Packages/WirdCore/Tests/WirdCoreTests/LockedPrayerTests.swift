import XCTest
import WirdCore

/// `Shared/SharedProgress.swift` and `Shared/LockedPrayer.swift`, as the lock's extensions compile them: whether the apps
/// are locked at a moment, and when iOS is asked to wake the monitor.
final class LockedPrayerTests: XCTestCase {
    private let adhan = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ minutes: Double) -> Date { adhan.addingTimeInterval(minutes * 60) }
    private func prayer(_ slot: String, _ from: Double, _ to: Double) -> LockedPrayer { LockedPrayer(slot: slot, start: at(from), end: at(to)) }

    private func progress(reading: Bool = false, done: Bool = false, prayers: [LockedPrayer]) -> SharedProgress {
        var p = SharedProgress()
        p.day = "2027-01-15"
        p.target = 5
        p.pagesRead = done ? 5 : 0
        p.lockOn = reading
        p.prayers = prayers
        return p
    }

    func testFromTheAdhanToTheEnd() {
        let p = progress(prayers: [prayer("dhuhr", 0, 20)])
        XCTAssertFalse(p.shouldShield(at: at(-0.01)))
        XCTAssertTrue(p.shouldShield(at: at(0)))
        XCTAssertTrue(p.shouldShield(at: at(19.99)))
        XCTAssertFalse(p.shouldShield(at: at(20)))
    }

    /// Ticked, the prayer isn't in the list any more: open at once, unless the reading holds them.
    func testTickedOpensAtOnceButForTheReading() {
        XCTAssertFalse(progress(prayers: [prayer("asr", 200, 220)]).shouldShield(at: at(5)))
        XCTAssertTrue(progress(reading: true, prayers: [prayer("asr", 200, 220)]).shouldShield(at: at(5)))
        XCTAssertFalse(progress(reading: true, done: true, prayers: [prayer("asr", 200, 220)]).shouldShield(at: at(5)))
    }

    /// The reading done or not, the prayer holds; afterwards each goes its own way.
    func testBesideTheReadingLock() {
        let read = progress(reading: true, done: true, prayers: [prayer("dhuhr", 0, 20)])
        XCTAssertFalse(read.shouldShield(at: at(-1)))
        XCTAssertTrue(read.shouldShield(at: at(1)))
        XCTAssertFalse(read.shouldShield(at: at(21)))
        let unread = progress(reading: true, prayers: [prayer("dhuhr", 0, 20)])
        for minute in [-1.0, 1, 21] { XCTAssertTrue(unread.shouldShield(at: at(minute))) }
        XCTAssertNil(unread.prayer(at: at(21)))
    }

    /// Five minutes are five minutes, over an adhan as well, and then what holds holds again.
    func testAShortUnlockLiftsBothLocks() {
        var p = progress(reading: true, prayers: [prayer("dhuhr", 0, 20)])
        p.emergencyUntil = at(3)
        XCTAssertFalse(p.shouldShield(at: at(-1)))
        XCTAssertFalse(p.shouldShield(at: at(2)))
        XCTAssertTrue(p.shouldShield(at: at(3)))
    }

    /// But never a pause begun by hand, which goes on over the prayer's own end.
    func testAPauseByHandHoldsWhateverElse() {
        var p = progress(done: true, prayers: [prayer("dhuhr", 0, 20)])
        p.prayerPauseUntil = at(25)
        p.emergencyUntil = at(30)
        XCTAssertTrue(p.shouldShield(at: at(5)))
        XCTAssertTrue(p.shouldShield(at: at(24)))
        XCTAssertFalse(p.shouldShield(at: at(25)))
    }

    /// On Eid only the reading rests.
    func testOnEidThePrayersStillLock() {
        var p = progress(reading: true, prayers: [prayer("dhuhr", 0, 20)])
        p.quiet = [DateInterval(start: at(-600), end: at(600))]
        XCTAssertFalse(p.shouldShield(at: at(-1)))
        XCTAssertTrue(p.shouldShield(at: at(1)))
        XCTAssertFalse(p.shouldShield(at: at(21)))
        XCTAssertTrue(p.shouldShield(at: at(601)))
    }

    /// The monitor's new day (`day` empty) changes nothing for the prayers, so it can come before or after Fajr's own call.
    func testTheNewDayAndFajrInEitherOrder() {
        var p = progress(reading: true, done: true, prayers: [prayer("fajr", 0, 20)])
        XCTAssertTrue(p.shouldShield(at: at(0)))
        p.day = ""; p.pagesRead = 0; p.pausedDay = "2027-01-15"
        XCTAssertTrue(p.shouldShield(at: at(0)))
        XCTAssertEqual(p.prayer(at: at(0))?.slot, "fajr")
    }

    func testOfTwoCloseTogetherTheLaterIsSaid() {
        let p = progress(prayers: [prayer("maghrib", 0, 15), prayer("isha", 10, 30)])
        XCTAssertEqual(p.prayer(at: at(9))?.slot, "maghrib")
        XCTAssertEqual(p.prayer(at: at(12))?.slot, "isha")
        XCTAssertTrue((0..<30).allSatisfy { p.shouldShield(at: at(Double($0))) })
    }

    // MARK: When iOS wakes the monitor

    private func clock(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .islamicUmmAlQura)        // as a phone in Saudi Arabia may be set
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    func testEachPrayersNextHours() {
        let zone = "Asia/Riyadh"
        let day = DayKey(year: 2027, month: 1, day: 15).startDate(in: TimeZone(identifier: zone)!)
        func on(_ hour: Int, _ minute: Int, day n: Int = 0) -> Date { day.addingTimeInterval(TimeInterval(((n * 24 + hour) * 60 + minute) * 60)) }
        let week = [LockedPrayer(slot: "dhuhr", start: on(12, 30), end: on(12, 50)), LockedPrayer(slot: "isha", start: on(23, 50), end: on(24, 10)),
                    LockedPrayer(slot: "dhuhr", start: on(12, 31, day: 1), end: on(12, 51, day: 1))]
        func marks(_ now: Date, _ zone: String = zone) -> [String: String] {
            LockedPrayer.hours(of: week, at: now, calendar: clock(zone)).mapValues(\.mark)
        }
        // Five minutes over each prayer's end, which iOS warns of.
        XCTAssertEqual(marks(on(9, 0)), ["dhuhr": "12:30:0 12:55:0", "isha": "23:50:0 0:15:0"])
        XCTAssertEqual(marks(on(12, 40))["dhuhr"], "12:30:0 12:55:0", "running: iOS is asked for nothing new")
        XCTAssertEqual(marks(on(12, 50))["dhuhr"], "12:31:0 12:56:0")
        XCTAssertEqual(marks(on(24, 5))["isha"], "23:50:0 0:15:0")
        XCTAssertNil(marks(on(24, 10))["isha"])
        // The phone in another zone: the same moments, by its clock.
        XCTAssertEqual(marks(on(9, 0), "Europe/London")["dhuhr"], "9:30:0 9:55:0")
        let hours = LockedPrayer.hours(of: week, at: on(9, 0), calendar: clock(zone))["dhuhr"]
        XCTAssertNil(hours?.start.day)
        XCTAssertNil(hours?.start.year)
    }

    /// A whole week with the app closed, every prayer's calls late, doubled and out of order, and iOS holding only what it was
    /// last given: the apps are locked exactly in the windows.
    func testAWeekWithTheAppClosed() {
        for place in [PrayerLocation.makkah, PrayerLocation(latitude: 59.91, longitude: 10.75, timeZoneID: "Europe/Oslo", countryCode: "NO", cityName: nil)] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = place.timeZone
            // Oslo's clocks go forward on 28 March.
            let start = DayKey(year: 2027, month: 3, day: 25).startDate(in: place.timeZone)
            let options = ReminderOptions(location: place, method: place.automaticMethod, hanafiAsr: false, prayerReminders: false,
                                          splitAfterPrayers: true, readingSlots: [], scheduledGoal: nil, resetsAtFajr: true)
            let week = PrayerWindow.ahead(options, minutes: 20, state: WirdState(goal: .daily(pages: 5)),
                                          hijri: HijriCalendar(timeZone: place.timeZone), now: start)
                .map { LockedPrayer(slot: $0.slot.rawValue, start: $0.start, end: $0.end) }
            let p = progress(prayers: week)
            var asked = LockedPrayer.hours(of: week, at: start, calendar: calendar)
            var shielded = false, begun = Set<Date>(), ended = Set<Date>()
            // Every minute, whether one of the hours iOS holds begins or ends there; that call works everything out anew.
            for minute in 0..<(7 * 24 * 60) {
                let now = start.addingTimeInterval(TimeInterval(minute * 60))
                let c = calendar.dateComponents([.hour, .minute, .second], from: now)
                let warned = calendar.dateComponents([.hour, .minute, .second], from: now.addingTimeInterval(TimeInterval(LockedPrayer.Hours.spare * 60)))
                for _ in 0..<2 where asked.values.contains(where: { $0.start == c || $0.end == c || $0.end == warned }) {
                    shielded = p.shouldShield(at: now)
                    asked = LockedPrayer.hours(of: week, at: now, calendar: calendar)
                }
                XCTAssertEqual(shielded, p.shouldShield(at: now), "\(now)")
                if shielded { begun.formUnion(week.filter { $0.start == now }.map(\.start)) }
                if !shielded { ended.formUnion(week.filter { $0.end == now }.map(\.end)) }
                if shielded != p.shouldShield(at: now) { break }
            }
            XCTAssertEqual(begun.count, 35)
            XCTAssertGreaterThan(ended.count, 30)
        }
    }

    // MARK: What is kept

    /// An extension saving its part never writes the prayers, and an older app's progress still opens.
    func testThePrayersAreKeptApart() throws {
        let p = progress(reading: true, prayers: [prayer("dhuhr", 0, 20)])
        let json = String(decoding: try JSONEncoder().encode(p), as: UTF8.self)
        XCTAssertFalse(json.contains("dhuhr"))
        var read = try JSONDecoder().decode(SharedProgress.self, from: Data(json.utf8))
        XCTAssertEqual(read.prayers, [])
        read.prayers = p.prayers
        XCTAssertEqual(read, p)
        XCTAssertEqual(try JSONDecoder().decode([LockedPrayer].self, from: JSONEncoder().encode(p.prayers)), p.prayers)
    }
}
