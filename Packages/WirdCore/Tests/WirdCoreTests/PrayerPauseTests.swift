import XCTest
@testable import WirdCore

final class PrayerPauseTests: XCTestCase {
    func testWallEditsDoNotChangeElapsedTimeAndRelaunchIsClamped() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let pause = PrayerPause(slot: .dhuhr, start: start, minutes: 20, locks: false)
        let instant = ContinuousClock.now
        let timer = PauseCountdown(pause, savedEnd: nil, wallNow: start, instant: instant)
        let later = instant.advanced(by: .seconds(300))
        for shift in [-3600, 3600] {
            let wall = start.addingTimeInterval(TimeInterval(300 + shift))
            let corrected = timer.recoveryEnd(wallNow: wall, instant: later)
            XCTAssertEqual(corrected.timeIntervalSince(wall), 900)
            let restored = PauseCountdown(pause, savedEnd: corrected, wallNow: wall, instant: later)
            XCTAssertEqual(restored.remaining(at: later), 900)
            let cold = PauseCountdown(pause, savedEnd: nil, wallNow: wall, instant: later)
            XCTAssertEqual(cold.remaining(at: later), shift < 0 ? 1200 : 0)
        }
        XCTAssertEqual(timer.remaining(at: instant.advanced(by: .seconds(1201))), 0)
    }

    func testRestoredIshaRequiresConfirmationAndStaysOnTheOriginalDay() throws {
        let today = DayKey(year: 2027, month: 2, day: 20)
        let start = today.startDate(in: PrayerLocation.makkah.timeZone).addingTimeInterval(295 * 60)
        let pause = PrayerPause(slot: .isha, start: start, minutes: 20, locks: true, day: today.previous)
        let saved = try JSONDecoder().decode(PrayerPause.self, from: JSONEncoder().encode(pause))
        var state = WirdState(goal: .daily(pages: 5))
        XCTAssertTrue(saved.needsConfirmation(in: state, today: today))
        XCTAssertFalse(saved.needsConfirmation(in: state, today: today.next), "two days on, it isn't asked any more")
        XCTAssertTrue(state.days.isEmpty)
        XCTAssertTrue(state.confirmPrayer(of: saved, fallbackDay: today))
        XCTAssertFalse(saved.needsConfirmation(in: state, today: today))
        XCTAssertFalse(state.confirmPrayer(of: saved, fallbackDay: today))
        XCTAssertEqual(state.days[today.previous]?.prayers, [.isha])
        XCTAssertNil(state.days[today])
        let unslotted = PrayerPause(slot: nil, start: start, minutes: 20, locks: false, day: today)
        XCTAssertFalse(unslotted.needsConfirmation(in: state, today: today))
        XCTAssertFalse(state.confirmPrayer(of: unslotted, fallbackDay: today))
    }
}
