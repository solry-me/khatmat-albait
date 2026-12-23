import XCTest
@testable import WirdCore

/// Nothing read is lost to a full disk, a damaged file or a phone still locked. A folder standing in a
/// file's place is what "the disk refuses" and "can't be read yet" look like here: it works as root too.
final class SavedFilesTests: XCTestCase {
    /// Pages 1 to 6 marked verse by verse, and a record that only knows of 1 to 3.
    func testMarksTheRecordKnowsNothingOfComeBackUnread() {
        let quran = Quran.shared, day = DayKey(year: 2027, month: 1, day: 20)
        func verses(_ pages: ClosedRange<Int>) -> Set<VerseRef> { Set(pages.flatMap(quran.verses(onPage:))) }
        var record = WirdState(goal: .daily(pages: 5))
        for page in 1...3 { record.markRead(page: page, day: day) }
        let half = quran.verses(onPage: 7)[0]
        XCTAssertEqual(record.borneOut(verses(1...6).union([half])), verses(1...3).union([half]), "a page half read stays so")
        XCTAssertEqual(record.borneOut(verses(1...3)), verses(1...3))
        // Closed just as a khatmah was finished: the record is in the next round, the marks still in the last.
        for page in 4...Quran.pageCount { record.markRead(page: page, day: day.next) }
        XCTAssertEqual(record.khatmahsCompleted, 1)
        XCTAssertTrue(record.borneOut(verses(1...Quran.pageCount)).isEmpty)
    }

    private var folder = URL(fileURLWithPath: "/")
    private let day = DayKey(year: 2027, month: 2, day: 8)

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("saved-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func file(_ name: String) -> URL { folder.appendingPathComponent("\(name).json") }
    /// A new launch of the app.
    private func launch() -> SavedFiles { SavedFiles(directory: folder) }

    private func refuse(_ name: String) throws {
        try? FileManager.default.moveItem(at: file(name), to: folder.appendingPathComponent("\(name).put-by"))
        try FileManager.default.createDirectory(at: file(name).appendingPathComponent("full"), withIntermediateDirectories: true)
    }
    private func accept(_ name: String) throws {
        try FileManager.default.removeItem(at: file(name))
        try? FileManager.default.moveItem(at: folder.appendingPathComponent("\(name).put-by"), to: file(name))
    }

    private func read(_ pages: ClosedRange<Int>) -> WirdState {
        var state = WirdState(goal: .daily(pages: 20))
        for page in pages { state.markRead(page: page, day: day) }
        return state
    }

    // MARK: A full disk

    func testARefusedSaveIsRememberedAndRetried() throws {
        let files = launch()
        files.save(read(1...1), as: "wird")
        XCTAssertFalse(files.hasUnsaved)
        try refuse("wird")
        files.save(read(1...9), as: "wird")
        files.save(read(1...10), as: "wird")
        XCTAssertTrue(files.hasUnsaved, "the app can say so")
        files.retryUnsaved()
        XCTAssertTrue(files.hasUnsaved)
        // Another file is not held back by it.
        files.save([1, 2], as: "verses")
        XCTAssertEqual(launch().load([Int].self, from: "verses"), [1, 2])
        try accept("wird")
        XCTAssertEqual(launch().load(WirdState.self, from: "wird"), read(1...1), "what was there is whole")
        files.retryUnsaved()
        XCTAssertFalse(files.hasUnsaved)
        XCTAssertEqual(launch().load(WirdState.self, from: "wird"), read(1...10), "the newest, not the first refused")
    }

    /// 1 Ramadan on a full phone, as AppModel.refreshDay does it: the record starts the waiting
    /// khatmah, then the settings forget it.
    func testTheRamadanPlanSurvivesAFullDiskWhicheverFileIsRefused() throws {
        let plan = WirdGoal.khatmah(count: 1, start: day, end: day.adding(days: 28), deadline: .ramadan(year: 1448, extraDays: 0))
        func start(_ files: SavedFiles, _ state: inout WirdState, _ settings: inout AppSettings) {
            guard let scheduled = settings.scheduledGoal else { return }
            if !state.hasStarted(scheduled) {
                state.startFreshRound()
                state.setGoal(scheduled, today: day)
                files.save(state, as: "wird")
            }
            settings.scheduledGoal = nil
            files.save(settings, as: "settings", after: "wird")
        }
        for refused in ["settings", "wird"] {
            var settings = AppSettings()
            settings.scheduledGoal = plan
            var state = WirdState(goal: .daily(pages: 5))
            for page in 1...95 { state.markRead(page: page, day: day.previous) }      // the warm-up
            let files = launch()
            files.save(settings, as: "settings"); files.save(state, as: "wird")
            try refuse(refused)
            start(files, &state, &settings)
            for page in 1...42 { state.markRead(page: page, day: day) }
            files.save(state, as: "wird")
            try accept(refused)

            // Closed before any retry, and opened again.
            let next = launch()
            var state2 = try XCTUnwrap(next.load(WirdState.self, from: "wird"))
            var settings2 = try XCTUnwrap(next.load(AppSettings.self, from: "settings"))
            XCTAssertEqual(settings2.scheduledGoal, plan, "\(refused): the settings never run ahead of the record")
            start(next, &state2, &settings2)
            XCTAssertEqual(state2.goal, plan, refused)
            XCTAssertNil(settings2.scheduledGoal)
            // Where the pages reached the disk, starting the plan again doesn't wipe them.
            XCTAssertEqual(state2.khatmahPages.count, refused == "settings" ? 42 : 0, refused)
            XCTAssertEqual(state2.nextPage, refused == "settings" ? 43 : 1, refused)
            for name in ["settings", "wird"] { try? FileManager.default.removeItem(at: file(name)) }
        }
    }

    // MARK: A damaged file

    func testTheBackupIsTheLastFileReadWhole() throws {
        // A setup done in one sitting: the daily copy kept only its first step.
        var settings = AppSettings()
        settings.displayName = "عبدالله"
        let first = launch()
        first.save(settings, as: "settings")
        settings.location = .makkah
        settings.onboardingDone = true
        first.save(settings, as: "settings")
        XCTAssertEqual(launch().load(AppSettings.self, from: "settings"), settings)
        try Data().write(to: file("settings"))
        XCTAssertEqual(launch().load(AppSettings.self, from: "settings"), settings, "the setup isn't asked again")
    }

    func testDamagedFilesFallBackAndAreKeptAside() throws {
        for junk in ["", "{\"goal\":", "null", "[]", "\0\0"] {
            launch().save(read(1...3), as: "wird")
            XCTAssertEqual(launch().load(WirdState.self, from: "wird"), read(1...3))
            try Data(junk.utf8).write(to: file("wird"))
            XCTAssertEqual(launch().load(WirdState.self, from: "wird"), read(1...3), junk)
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("wird.unreadable.json").path))
            for name in ["wird", "wird.bak", "wird.unreadable"] { try? FileManager.default.removeItem(at: file(name)) }
        }
    }

    func testAFileReadOnlyInPartLeavesTheBackupAlone() throws {
        launch().save(read(1...3), as: "wird")
        let good = try Data(contentsOf: folder.appendingPathComponent("wird.bak.json"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file("wird"))) as? [String: Any])
        for (key, value) in [("later", 1 as Any), ("goal", "a goal from a later version" as Any)] {
            var newer = json
            newer[key] = value
            let data = try JSONSerialization.data(withJSONObject: newer)
            try data.write(to: file("wird"))
            let files = launch()
            XCTAssertEqual(files.load(WirdState.self, from: "wird")?.khatmahPages.count, 3)
            files.save(read(1...4), as: "wird")
            XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("wird.bak.json")), good, key)
        }
    }

    // MARK: Before the first unlock

    func testAFileThatCantBeReadYetIsNeverWrittenOver() throws {
        launch().save(read(1...5), as: "wird")
        try refuse("wird")
        let files = launch()
        XCTAssertNil(files.load(WirdState.self, from: "wird"))
        XCTAssertTrue(files.hasBlocked)
        files.save(WirdState(goal: .daily(pages: 5)), as: "wird")
        XCTAssertFalse(files.hasUnsaved, "nor kept to be written over it later")
        try accept("wird")
        files.retryUnsaved()
        files.retryBlocked()
        XCTAssertEqual(files.load(WirdState.self, from: "wird"), read(1...5))
        XCTAssertFalse(files.hasBlocked)
    }

    func testAPrayerTickedBeforeTheUnlockIsHeldOnce() {
        let fajr = HeldPrayer(slot: .fajr, day: day), isha = HeldPrayer(slot: .isha, day: day.previous)
        let files = launch()
        files.hold(isha, as: "held-prayers")
        files.hold(fajr, as: "held-prayers")
        // iOS closed the app before the unlock: the next launch finds both, once.
        let next = launch()
        XCTAssertEqual(next.takeHeld(HeldPrayer.self, from: "held-prayers"), [isha, fajr])
        XCTAssertEqual(next.takeHeld(HeldPrayer.self, from: "held-prayers"), [])
        XCTAssertEqual(launch().takeHeld(HeldPrayer.self, from: "held-prayers"), [])
    }
}
