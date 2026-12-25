import XCTest
@testable import WirdCore

/// Saves written by 1.0 must open in every later version. These two files are the format the launch build writes,
/// frozen on 21 Dec 2026: never edit them; add a v1.1 pair beside them when the format changes, and keep both decoding.
final class PersistenceFixtureTests: XCTestCase {
    static let settingsV1 = #"""
{"activePause":{"day":"2027-02-08","locks":true,"minutes":15,"slot":"asr","start":823792800},"avatar":"son","cantAffordGranted":true,"displayName":"عبدالله","emergencyUnlocksUsed":{"2027-02-08":2},"followSky":false,"hanafiAsr":false,"hijriAdjustment":1,"location":{"cityName":"مكة المكرمة","countryCode":"SA","latitude":21.4225,"longitude":39.8262,"timeZoneID":"Asia\/Riyadh"},"lockEnabled":true,"nightReminderMinute":200,"nightReminders":true,"onboardingAnswers":{"forFamily":true,"hope":"calm","obstacles":["phone"],"phoneHours":5},"onboardingDone":true,"pauseLength":15,"pendingIntent":"family","prayerReminders":true,"ramadanLength":{"1448":30},"readerFontSize":28,"readerLayoutChoice":"pages","readerTheme":"night","readingPrayers":["isha","maghrib","fajr"],"readingReminders":true,"resetRule":"midnight","scheduledGoal":{"khatmah":{"count":2,"deadline":{"ramadan":{"extraDays":0,"year":1448}},"end":"2027-03-09","start":"2027-02-08"}},"splitAfterPrayers":true,"trialEndsAt":824192800,"trialReminders":false}
"""#

    static let wirdV1 = #"""
{"days":{"2027-02-08":{"completedAt":823692800,"newlyCoveredPages":21,"night":[],"pages":[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21],"prayers":["isha","fajr"],"target":21},"2027-02-09":{"completedAt":823779200,"newlyCoveredPages":21,"night":[],"pages":[22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42],"prayers":["isha","fajr"],"target":21},"2027-02-10":{"completedAt":823865600,"newlyCoveredPages":21,"night":[],"pages":[43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63],"prayers":["isha","fajr"],"target":21},"2027-02-11":{"completedAt":823952000,"newlyCoveredPages":21,"night":[],"pages":[64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84],"prayers":["fajr","isha"],"target":21},"2027-02-12":{"completedAt":824038400,"newlyCoveredPages":21,"night":[],"pages":[85,86,87,88,89,90,91,92,93,94,95,96,97,98,99,100,101,102,103,104,105],"prayers":["isha","fajr"],"target":21},"2027-02-14":{"night":["qiyam"],"pages":[],"prayers":[],"target":22}},"goal":{"khatmah":{"count":1,"deadline":{"ramadan":{"extraDays":0,"year":1448}},"end":"2027-03-08","start":"2027-02-08"}},"goalPagesRead":105,"goalRoundsStore":0,"khatmahPagesStore":[37,66,73,90,4,24,63,59,64,19,49,104,46,29,58,81,72,85,31,69,43,70,103,36,56,80,82,60,38,98,40,61,55,89,9,105,14,67,13,86,12,21,8,1,94,30,22,45,42,71,62,52,18,34,10,99,78,6,44,92,5,102,27,50,74,41,77,100,65,17,7,28,96,53,93,3,15,101,32,35,2,39,25,91,51,83,26,87,20,23,48,68,47,79,76,95,16,84,33,57,11,75,88,54,97],"khatmahsCompleted":0,"nextPage":106,"pausedDays":["2027-02-13"],"shawwalFasts":{"1447":[0,3]}}
"""#

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    func testSettingsV1Decode() throws {
        let s = try decode(AppSettings.self, Self.settingsV1)
        XCTAssertTrue(s.onboardingDone)
        XCTAssertEqual(s.displayName, "عبدالله")
        XCTAssertEqual(s.avatar, "son")
        XCTAssertEqual(s.location?.timeZoneID, "Asia/Riyadh")
        XCTAssertNil(s.method)
        XCTAssertEqual(s.hijriAdjustment, 1)
        XCTAssertEqual(s.ramadanLength, [1448: 30])
        XCTAssertTrue(s.prayerReminders)
        XCTAssertEqual(s.readingReminders, true)
        XCTAssertEqual(s.trialReminders, false)
        XCTAssertEqual(s.readingPrayers, [.fajr, .maghrib, .isha])
        XCTAssertEqual(s.resetRule, .midnight)
        XCTAssertEqual(s.readerFontSize, 28)
        XCTAssertEqual(s.readerTheme, .night)
        XCTAssertEqual(s.readerLayoutChoice, .pages)
        XCTAssertEqual(s.followSky, false)
        XCTAssertEqual(s.nightReminders, true)
        XCTAssertEqual(s.nightReminderMinute, 200)
        XCTAssertEqual(s.pauseLength, 15)
        XCTAssertEqual(s.activePause?.slot, .asr)
        XCTAssertTrue(s.lockEnabled)
        XCTAssertEqual(s.emergencyUnlocksUsed, [DayKey(year: 2027, month: 2, day: 8): 2])
        XCTAssertTrue(s.cantAffordGranted)
        XCTAssertNotNil(s.trialEndsAt)
        XCTAssertEqual(s.onboardingAnswers?.phoneHours, 5)
        XCTAssertEqual(s.pendingIntent, "family")
        if case let .khatmah(count, _, _, _)? = s.scheduledGoal { XCTAssertEqual(count, 2) } else { XCTFail("scheduledGoal") }
    }

    /// Later than 1.0: the day the app was last opened. Missing, it isn't known; its key stays as it is here.
    func testTheDayOfTheLastOpeningIsOptional() throws {
        XCTAssertNil(try decode(AppSettings.self, Self.settingsV1).openedOn)
        let json = Self.settingsV1.replacingOccurrences(of: #""onboardingDone":true"#, with: #""onboardingDone":true,"openedOn":"2027-02-14""#)
        let s = try decode(AppSettings.self, json)
        XCTAssertEqual(s.openedOn, DayKey(year: 2027, month: 2, day: 14))
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s)), s)
        var before = s
        before.openedOn = nil
        XCTAssertEqual(before, try decode(AppSettings.self, Self.settingsV1))
    }

    /// Later than 1.0 too: the lock at each prayer, off until it is asked for.
    func testTheLockAtEachPrayerIsOptional() throws {
        XCTAssertNil(try decode(AppSettings.self, Self.settingsV1).prayerLock)
        XCTAssertNil(AppSettings().prayerLock)
        let s = try decode(AppSettings.self, Self.settingsV1.replacingOccurrences(of: #""lockEnabled":true"#, with: #""lockEnabled":true,"prayerLock":true"#))
        XCTAssertEqual(s.prayerLock, true)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s)), s)
        var before = s
        before.prayerLock = nil
        XCTAssertEqual(before, try decode(AppSettings.self, Self.settingsV1))
    }

    func testWirdV1Decode() throws {
        let w = try decode(WirdState.self, Self.wirdV1)
        XCTAssertEqual(w.days.count, 6)
        XCTAssertEqual(w.nextPage, 106)
        XCTAssertEqual(w.goalPagesRead, 105)
        XCTAssertEqual(w.khatmahPages.count, 105)
        XCTAssertEqual(w.goalRoundsCompleted, 0)
        XCTAssertEqual(w.pausedDays, [DayKey(year: 2027, month: 2, day: 13)])
        XCTAssertEqual(w.shawwalFasts, [1447: [0, 3]])
        let first = try XCTUnwrap(w.days[DayKey(year: 2027, month: 2, day: 8)])
        XCTAssertEqual(first.pages.count, 21)
        XCTAssertTrue(first.isComplete)
        XCTAssertEqual(first.prayers, [.fajr, .isha])
        XCTAssertEqual(w.days[DayKey(year: 2027, month: 2, day: 14)]?.night, [.qiyam])
        if case let .khatmah(count, _, _, deadline) = w.goal {
            XCTAssertEqual(count, 1)
            XCTAssertEqual(deadline, .ramadan(year: 1448, extraDays: 0))
        } else { XCTFail("goal") }
    }

    /// What this version writes reads back the same (the decoders and the synthesized encoders agree).
    func testRoundTrip() throws {
        let s = try decode(AppSettings.self, Self.settingsV1)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s)), s)
        let w = try decode(WirdState.self, Self.wirdV1)
        XCTAssertEqual(try JSONDecoder().decode(WirdState.self, from: JSONEncoder().encode(w)), w)
    }

    /// A value a later version wrote that this one can't read resets alone.
    func testUnknownValuesResetAlone() throws {
        var json = Self.settingsV1
            .replacingOccurrences(of: #""readerTheme":"night""#, with: #""readerTheme":"sepia""#)
            .replacingOccurrences(of: #""readingPrayers":["isha","maghrib","fajr"]"#, with: #""readingPrayers":["isha","duha","fajr"]"#)
            .replacingOccurrences(of: #""resetRule":"midnight""#, with: #""resetRule":7"#)
        json = json.replacingOccurrences(of: #""scheduledGoal":{"khatmah""#, with: #""scheduledGoal":{"juzPerDay""#)
        let s = try decode(AppSettings.self, json)
        XCTAssertEqual(s.readerTheme, .auto)
        XCTAssertEqual(s.readingPrayers, [.fajr, .isha])
        XCTAssertEqual(s.resetRule, .afterFajr)
        XCTAssertNil(s.scheduledGoal)
        XCTAssertEqual(s.displayName, "عبدالله")
        XCTAssertTrue(s.onboardingDone)
        XCTAssertEqual(s.ramadanLength, [1448: 30])
    }

    /// One day that can't be read is dropped; the others, the plan and the khatmah stay.
    func testCorruptDayAndUnknownGoalKeepTheRest() throws {
        let json = Self.wirdV1
            .replacingOccurrences(of: #""2027-02-09":{"completedAt""#, with: #""2027-02-09":{"target":"many","completedAt""#)
            .replacingOccurrences(of: #""prayers":["fajr","isha"]"#, with: #""prayers":["fajr","duha"]"#)
            .replacingOccurrences(of: #""goal":{"khatmah""#, with: #""goal":{"juzPerDay""#)
            .replacingOccurrences(of: #""pausedDays":["2027-02-13"]"#, with: #""pausedDays":["2027-02-13","someday"]"#)
        let w = try decode(WirdState.self, json)
        XCTAssertEqual(w.days.count, 6, "a wrongly typed target falls back alone")
        XCTAssertEqual(w.days[DayKey(year: 2027, month: 2, day: 9)]?.target, 0)
        XCTAssertEqual(w.days[DayKey(year: 2027, month: 2, day: 11)]?.prayers, [.fajr])
        XCTAssertEqual(w.goal, .daily(pages: 5))
        XCTAssertEqual(w.khatmahPages.count, 105)
        XCTAssertEqual(w.pausedDays, [DayKey(year: 2027, month: 2, day: 13)])
    }

    /// A save read in full says so; one with a value this version couldn't read says that too, so Storage keeps a copy
    /// aside and leaves the backup alone.
    func testLossyDecodingIsReported() throws {
        func lossy<T: Decodable>(_ type: T.Type, _ json: String) throws -> Bool {
            let flag = LossyDecoding()
            let decoder = JSONDecoder()
            decoder.userInfo[.lossy] = flag
            _ = try decoder.decode(type, from: Data(json.utf8))
            return flag.happened
        }
        XCTAssertFalse(try lossy(AppSettings.self, Self.settingsV1))
        XCTAssertFalse(try lossy(WirdState.self, Self.wirdV1))
        XCTAssertFalse(try lossy(AppSettings.self, "{}"))
        XCTAssertTrue(try lossy(AppSettings.self, Self.settingsV1.replacingOccurrences(of: #""readerTheme":"night""#, with: #""readerTheme":"sepia""#)))
        XCTAssertTrue(try lossy(WirdState.self, Self.wirdV1.replacingOccurrences(of: #""prayers":["fajr","isha"]"#, with: #""prayers":["fajr","duha"]"#)))
        XCTAssertTrue(try lossy(WirdState.self, Self.wirdV1.replacingOccurrences(of: #""goal":{"khatmah""#, with: #""goal":{"juzPerDay""#)))
    }

    /// Keys missing (an older save) take their defaults; optionals that migrate from nil stay nil.
    func testMissingKeysTakeDefaults() throws {
        let s = try decode(AppSettings.self, "{}")
        XCTAssertEqual(s, AppSettings().withMigratingNils)
        XCTAssertNil(s.readingReminders)
        XCTAssertNil(s.trialReminders)
        let w = try decode(WirdState.self, "{}")
        XCTAssertEqual(w.goal, .daily(pages: 5))
        XCTAssertEqual(w.nextPage, 1)
        XCTAssertTrue(w.days.isEmpty)
    }

    /// The mushaf's look is written back without touching anything else, and a layout never chosen stays so.
    func testTheMushafsLookIsOnlyItsLook() {
        var s = AppSettings()
        s.readerLook.theme = .night
        s.readerLook.fontSize = 30
        XCTAssertEqual(s.readerTheme, .night)
        XCTAssertEqual(s.readerFontSize, 30)
        XCTAssertNil(s.readerLayoutChoice)
        s.readerLook.layout = .pages
        XCTAssertEqual(s.readerLayoutChoice, .pages)
        s.readerLook = AppSettings().readerLook
        s.readerLayoutChoice = nil
        XCTAssertEqual(s, AppSettings())
    }
}

private extension AppSettings {
    /// A fresh AppSettings with the optionals that synthesized decoding left nil when absent.
    var withMigratingNils: AppSettings {
        var s = self
        s.readingReminders = nil
        s.trialReminders = nil
        return s
    }
}
