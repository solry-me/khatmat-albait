import XCTest
@testable import WirdCore

/// Two reminders never ring in the same breath, and what a closed phone shows stays true.
final class ReminderClashTests: XCTestCase {
    private func place(_ lat: Double, _ lon: Double, _ tz: String, _ country: String) -> PrayerLocation {
        PrayerLocation(latitude: lat, longitude: lon, timeZoneID: tz, countryCode: country, cityName: nil)
    }

    private func at(_ day: DayKey, _ hour: Int, _ tz: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: day.startDate(in: tz))!
    }

    /// The evening's nudge stops at 23:00 and Isha's reminder comes 20 minutes after its adhan: in London in
    /// June they rang minutes apart, about the same pages. In Reykjavik it was Maghrib's, in the same minute.
    func testTheEveningNudgeNeverRingsWithAPrayersReminder() {
        let places = [place(24.71, 46.68, "Asia/Riyadh", "SA"), place(51.5, -0.12, "Europe/London", "GB"),
                      place(53.35, -6.26, "Europe/Dublin", "IE"), place(52.52, 13.4, "Europe/Berlin", "DE"),
                      place(59.91, 10.75, "Europe/Oslo", "NO"), place(64.15, -21.94, "Atlantic/Reykjavik", "IS"),
                      place(-45.88, 170.5, "Pacific/Auckland", "NZ"), place(53.55, -113.49, "America/Edmonton", "CA")]
        var clashes: [String] = []
        for location in places {
            let tz = location.timeZone, hijri = HijriCalendar(timeZone: tz)
            for reset in [true, false] {
                let o = ReminderOptions(location: location, method: location.automaticMethod, hanafiAsr: false, prayerReminders: true,
                                        splitAfterPrayers: true, readingSlots: Set(PrayerSlot.obligatory), scheduledGoal: nil, resetsAtFajr: reset)
                for offset in stride(from: 0, to: 364, by: 7) {
                    let first = DayKey(year: 2027, month: 1, day: 1).adding(days: offset)
                    let plan = ReminderPlanner.plan(o, state: WirdState(goal: .daily(pages: 5)), hijri: hijri, now: at(first, 12, tz))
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
        let o = ReminderOptions(location: london, method: london.automaticMethod, hanafiAsr: false, prayerReminders: true,
                                splitAfterPrayers: true, readingSlots: Set(PrayerSlot.obligatory), scheduledGoal: nil, resetsAtFajr: true)
        var state = WirdState(goal: .daily(pages: 5))
        func plan(_ now: Date) -> [PlannedReminder] {
            ReminderPlanner.plan(o, state: state, hijri: HijriCalendar(timeZone: tz), now: now, days: 1)
        }
        let noon = plan(at(day, 12, tz)), isha = try XCTUnwrap(noon.first { $0.id == "prayer-\(day)-isha" })
        let nudge = try XCTUnwrap(noon.first { $0.kind == .wird })
        XCTAssertGreaterThanOrEqual(nudge.date, isha.date.addingTimeInterval(ReminderPlanner.nudgeGap))
        state.togglePrayer(.isha, day: day)
        XCTAssertEqual(plan(isha.date.addingTimeInterval(60)).first { $0.kind == .wird }, nudge)
    }
}
