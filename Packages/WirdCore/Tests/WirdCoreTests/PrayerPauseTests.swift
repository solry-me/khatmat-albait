import XCTest
@testable import WirdCore

final class PrayerPauseTests: XCTestCase {
    func testRestoredIshaRequiresConfirmationAndStaysOnTheOriginalDay() throws {
        let today = DayKey(year: 2027, month: 2, day: 20)
        let start = today.startDate(in: PrayerLocation.makkah.timeZone).addingTimeInterval(295 * 60)
        let pause = PrayerPause(slot: .isha, start: start, minutes: 20, locks: true, day: today.previous)
        let saved = try JSONDecoder().decode(PrayerPause.self, from: JSONEncoder().encode(pause))
        var state = WirdState(goal: .daily(pages: 5))
        XCTAssertTrue(saved.needsConfirmation(in: state))
        XCTAssertTrue(state.days.isEmpty)
        XCTAssertTrue(state.confirmPrayer(of: saved, fallbackDay: today))
        XCTAssertFalse(saved.needsConfirmation(in: state))
        XCTAssertFalse(state.confirmPrayer(of: saved, fallbackDay: today))
        XCTAssertEqual(state.days[today.previous]?.prayers, [.isha])
        XCTAssertNil(state.days[today])
        let unslotted = PrayerPause(slot: nil, start: start, minutes: 20, locks: false, day: today)
        XCTAssertFalse(unslotted.needsConfirmation(in: state))
        XCTAssertFalse(state.confirmPrayer(of: unslotted, fallbackDay: today))
    }
}
