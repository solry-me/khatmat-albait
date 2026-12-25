import XCTest
@testable import WirdCore

final class StreakTests: XCTestCase {
    let d0 = DayKey(year: 2027, month: 2, day: 8)
    func day(_ n: Int) -> DayKey { d0.adding(days: n) }

    /// A daily-1 state with each listed day read (one page each).
    func state(readOn offsets: [Int], paused: [Int] = []) -> WirdState {
        var s = WirdState(goal: .daily(pages: 1))
        for (i, n) in offsets.enumerated() { s.markRead(page: i % Quran.pageCount + 1, day: day(n)) }
        s.pausedDays = Set(paused.map(day))
        return s
    }

    func testEmptyState() {
        let s = WirdState(goal: .daily(pages: 1))
        XCTAssertEqual(s.streak(asOf: d0), 0)
        XCTAssertEqual(s.longestStreak(), 0)
    }

    func testTodayDoneCountsToday() {
        let s = state(readOn: [0, 1, 2])
        XCTAssertEqual(s.streak(asOf: day(2)), 3)
    }

    func testTodayNotYetDoneKeepsYesterdaysChain() {
        var s = state(readOn: [0, 1, 2])
        XCTAssertEqual(s.streak(asOf: day(3)), 3)    // today never opened
        _ = s.record(for: day(3))                    // opened, nothing read yet
        XCTAssertEqual(s.streak(asOf: day(3)), 3)
        s.markRead(page: 50, day: day(3))
        XCTAssertEqual(s.streak(asOf: day(3)), 4)
    }

    func testAMissedDayBreaksTheChain() {
        let s = state(readOn: [0, 1, 2, 4])
        XCTAssertEqual(s.streak(asOf: day(4)), 1)
        XCTAssertEqual(s.streak(asOf: day(5)), 1)    // today pending, yesterday read
        XCTAssertEqual(s.streak(asOf: day(6)), 0)    // yesterday missed
        // A day opened but left unfinished is also a miss.
        var t = state(readOn: [0, 1])
        _ = t.record(for: day(2))
        t.markRead(page: 100, day: day(3))
        XCTAssertEqual(t.streak(asOf: day(3)), 1)
    }

    func testPausedDaysBridgeWithoutAdding() {
        let s = state(readOn: [0, 1, 4], paused: [2, 3])
        XCTAssertEqual(s.streak(asOf: day(4)), 3)
        // Paused today and not read: the chain still stands.
        let t = state(readOn: [0, 1], paused: [2])
        XCTAssertEqual(t.streak(asOf: day(2)), 2)
        XCTAssertEqual(t.streak(asOf: day(3)), 2)    // today pending, yesterday paused
        XCTAssertEqual(t.streak(asOf: day(4)), 0)    // day 3 missed
        // A later pause keeps the reading but makes that day neutral for both streaks.
        let u = state(readOn: [0, 1, 2], paused: [1])
        XCTAssertEqual(u.streak(asOf: day(1)), 1)
        XCTAssertEqual(u.streak(asOf: day(2)), 2)
        XCTAssertEqual(u.longestStreak(), 2)
        XCTAssertEqual(u.days[day(1)]?.pages, [2])
        // A pause alone is not a streak.
        let v = state(readOn: [], paused: [0, 1, 2])
        XCTAssertEqual(v.streak(asOf: day(2)), 0)
    }

    func testADayWithNothingToReadBridges() {
        var s = state(readOn: [0, 1, 3])
        s.days[day(2)] = DayRecord(target: 0)       // e.g. the khatmah was already finished
        XCTAssertFalse(s.days[day(2)]!.isComplete)
        XCTAssertEqual(s.markRead(page: 10, day: day(2)), .counted)
        XCTAssertEqual(s.days[day(2)]?.pages, [10])
        XCTAssertNil(s.days[day(2)]?.completedAt)
        s.days[day(2)]?.completedAt = Date()   // persisted by an older version
        XCTAssertFalse(s.days[day(2)]!.isComplete)
        XCTAssertEqual(s.streak(asOf: day(3)), 3)
        XCTAssertEqual(s.longestStreak(), 3)
    }

    func testExtraReadingWithZeroTargetAndLegacyTimestampIsNeutral() throws {
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: d0))
        for page in 1...Quran.pageCount { s.markRead(page: page, day: d0) }
        s.days[d0] = nil
        XCTAssertEqual(s.markRead(page: 1, day: day(1)), .counted)
        XCTAssertNil(s.days[day(1)]?.completedAt)
        XCTAssertEqual(s.streak(asOf: day(1)), 0)
        s.days[day(1)]?.completedAt = Date()
        s.days[d0] = state(readOn: [0]).days[d0]
        s.days[day(2)] = state(readOn: [2]).days[day(2)]
        let restored = try JSONDecoder().decode(WirdState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(restored.days[day(1)]?.isComplete, false)
        XCTAssertEqual(restored.days[day(1)]?.pages, [1])
        XCTAssertEqual(restored.streak(asOf: day(2)), 2)
        XCTAssertEqual(restored.longestStreak(), 2)
    }

    func testCompletedAtCountsEvenBelowTheTarget() {
        var s = state(readOn: [0])
        var r = DayRecord(target: 10)
        r.pages = [1, 2]
        r.completedAt = Date()                        // finished before the target was raised
        s.days[day(1)] = r
        XCTAssertEqual(s.streak(asOf: day(1)), 2)
    }

    func testLongestStreak() {
        // Chains of 3 (days 0-2) and 5 (days 4-8, with a paused day 6 not counted: 4).
        let s = state(readOn: [0, 1, 2, 4, 5, 7, 8, 9], paused: [6])
        XCTAssertEqual(s.longestStreak(), 5)          // 4,5,(6),7,8,9
        XCTAssertEqual(s.streak(asOf: day(9)), 5)
        let gaps = state(readOn: [0, 2, 4, 6])
        XCTAssertEqual(gaps.longestStreak(), 1)
        // A long chain in the past beats the current one.
        let past = state(readOn: Array(0..<10) + [12, 13])
        XCTAssertEqual(past.longestStreak(), 10)
        XCTAssertEqual(past.streak(asOf: day(13)), 2)
    }

    func testLongestIsNeverBelowCurrent() {
        let s = state(readOn: [0, 1, 3, 4, 5, 6, 9, 10, 11], paused: [7, 8])
        for n in 0...14 {
            XCTAssertGreaterThanOrEqual(s.longestStreak(), s.streak(asOf: day(n)), "day \(n)")
        }
        XCTAssertEqual(s.streak(asOf: day(11)), 7)    // 3,4,5,6,(7),(8),9,10,11
    }
}

final class WirdStateTests: XCTestCase {
    let d0 = DayKey(year: 2027, month: 2, day: 8)

    func testGoalPagesReadCountsEachNewPageOnce() {
        var s = WirdState(goal: .daily(pages: 3))
        s.markRead(page: 10, day: d0)
        s.markRead(page: 10, day: d0)
        s.markRead(page: 11, day: d0)
        XCTAssertEqual(s.goalPagesRead, 2)
        // The same page on another day is a new reading.
        XCTAssertEqual(s.markRead(page: 10, day: d0.next), .counted)
        XCTAssertEqual(s.goalPagesRead, 3)
        XCTAssertEqual(s.days[d0]?.pages, [10, 11])
        XCTAssertEqual(s.days[d0.next]?.pages, [10])
    }

    func testDaysBeforeSetupWasFinishedAreNotMissed() {
        let today = d0.adding(days: 9)
        var s = WirdState(goal: .daily(pages: 5))
        _ = s.record(for: d0)                    // setup opened, and left at the city
        s.setGoal(.daily(pages: 8), today: today)
        let before = (0..<9).map { d0.adding(days: $0) }
        XCTAssertTrue(before.allSatisfy { Insights.light($0, in: s, today: today) == .missed }, "nine misses before the first page")
        s.startRecord(on: today)
        XCTAssertFalse(before.contains { Insights.light($0, in: s, today: today) == .missed })
        XCTAssertEqual(s.days[today]?.target, 8)
        // The settings lost and setup done again, over a year of reading: nothing goes.
        s.markRead(page: 1, day: today)
        let kept = s
        s.startRecord(on: today.adding(days: 30))
        XCTAssertEqual(s, kept)
    }

    func testCompletedWirdFiresOnceADay() {
        var s = WirdState(goal: .daily(pages: 2))
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(s.markRead(page: 1, day: d0, at: at), .counted)
        XCTAssertEqual(s.markRead(page: 2, day: d0, at: at), .completedWird)
        XCTAssertEqual(s.markRead(page: 3, day: d0, at: at.addingTimeInterval(60)), .counted)
        XCTAssertEqual(s.days[d0]?.completedAt, at)   // the first finishing moment is kept
        XCTAssertEqual(s.days[d0]?.progress, 1)
    }

    func testBookmarkFollowsTheLastPageRead() {
        var s = WirdState(goal: .daily(pages: 5))
        XCTAssertEqual(s.nextPage, 1)
        s.markRead(page: 300, day: d0)
        XCTAssertEqual(s.nextPage, 301)
        s.markRead(page: 12, day: d0)                 // went back to an earlier page
        XCTAssertEqual(s.nextPage, 13)
        s.markRead(page: 12, day: d0)                 // already counted: bookmark unchanged
        XCTAssertEqual(s.nextPage, 13)
    }

    /// Friday: from page 244 to al-Kahf (293 to 304) and back.
    func testAKhatmahLeftForAnotherSuraOffersItsPlaceBack() {
        var s = WirdState(goal: .daily(pages: 5))
        for p in 1...243 { s.markRead(page: p, day: d0.adding(days: -1)) }
        XCTAssertNil(s.leftPlace(on: d0), "reading on, page after page, leaves nothing behind")
        for p in 293...304 { s.markRead(page: p, day: d0) }
        XCTAssertEqual(s.nextPage, 305)
        XCTAssertEqual(s.leftPlace(on: d0), 244)
        s.markRead(page: 562, day: d0)                  // al-Mulk that night: still the khatmah's place, not al-Kahf's
        XCTAssertEqual(s.leftPlace(on: d0.next), 244)
        XCTAssertEqual(s.leftPlace(on: d0.adding(days: 2)), 244)
        XCTAssertNil(s.leftPlace(on: d0.adding(days: 3)), "by then the reading has its new place")
        s.returnToLeftPlace(on: d0.next)
        XCTAssertEqual(s.nextPage, 244)
        XCTAssertNil(s.leftPlace(on: d0.next))
        for p in 244...292 { s.markRead(page: p, day: d0.next) }
        XCTAssertNil(s.leftPlace(on: d0.next))
    }

    /// Two pages taken back, one after the other: the place offered is the one before them, not one they made.
    func testUndoGivesBackThePlaceOfferedToo() throws {
        var s = WirdState(goal: .daily(pages: 5))
        for p in 1...99 { s.markRead(page: p, day: d0.adding(days: -1)) }
        s.markRead(page: 200, day: d0)
        XCTAssertEqual(s.leftPlace(on: d0), 100)
        var steps: [WirdState] = [s]
        for p in [100, 300] { s.markRead(page: p, day: d0); steps.append(s) }
        XCTAssertEqual(s.leftPlace(on: d0), 101)
        s.takeBack(try XCTUnwrap(steps[2].receipt(for: 300, on: d0, since: steps[1])))
        s.takeBack(try XCTUnwrap(steps[1].receipt(for: 100, on: d0, since: steps[0])))
        XCTAssertEqual(s.nextPage, 201)
        XCTAssertEqual(s.leftPlace(on: d0), 100)
    }

    /// A damaged save must not send Home to a page that doesn't exist.
    func testAPlaceOutsideTheMushafIsNeverOffered() throws {
        var s = WirdState(goal: .daily(pages: 5))
        for p in 1...20 { s.markRead(page: p, day: d0) }
        s.markRead(page: 300, day: d0)
        XCTAssertEqual(s.leftPlace(on: d0), 21)
        let json = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        for wrong in ["0", "605", "-3"] {
            let damaged = json.replacingOccurrences(of: #""page":21"#, with: #""page":\#(wrong)"#)
            XCTAssertNotEqual(damaged, json)
            XCTAssertNil(try JSONDecoder().decode(WirdState.self, from: Data(damaged.utf8)).leftPlace(on: d0))
        }
    }

    func testNoPlaceIsOfferedWhereNoneIsLost() throws {
        var fresh = WirdState(goal: .daily(pages: 5))
        fresh.markRead(page: 300, day: d0)              // the khatmah begins here, from a paper mushaf
        XCTAssertNil(fresh.leftPlace(on: d0))

        var s = WirdState(goal: .daily(pages: 5))
        for p in 1...20 { s.markRead(page: p, day: d0) }
        s.markRead(page: 300, day: d0, keepsBookmark: true)
        XCTAssertNil(s.leftPlace(on: d0), "read for the house, one's own place stays")
        let before = s
        s.markRead(page: 400, day: d0)
        XCTAssertEqual(s.leftPlace(on: d0), 21)
        XCTAssertEqual(try JSONDecoder().decode(WirdState.self, from: JSONEncoder().encode(s)), s, "kept with the record")
        var undone = s
        undone.takeBack(try XCTUnwrap(s.receipt(for: 400, on: d0, since: before)))
        XCTAssertEqual(undone.nextPage, 21)
        XCTAssertNil(undone.leftPlace(on: d0), "marked by mistake and taken back")
        var read = s
        read.markRead(page: 21, day: d0)
        XCTAssertNil(read.leftPlace(on: d0), "read after all")
        _ = s.confirmPaperReading(on: d0)
        s.startFreshRound()
        XCTAssertNil(s.leftPlace(on: d0))
    }

    func testTheLastPageIsAKhatmahEvenBeforeTheWirdIsDone() {
        var s = WirdState(goal: .daily(pages: 5))
        // The mushaf read over earlier days, the last page today.
        for p in 1..<604 { s.markRead(page: p, day: d0.adding(days: -1 - p / 20)) }
        XCTAssertEqual(s.markRead(page: 604, day: d0), .completedKhatmah(wirdAlsoCompleted: false))
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertEqual(s.nextPage, 1)
        XCTAssertTrue(s.khatmahPages.isEmpty, "the next khatmah starts from nothing")
        for p in 1...4 { s.markRead(page: p, day: d0) }
        XCTAssertTrue(s.days[d0]!.isComplete)
        XCTAssertEqual(s.khatmahsCompleted, 1)
    }

    func testTheLastPageAloneIsNotAKhatmah() {
        var s = WirdState(goal: .daily(pages: 5))
        // Juz Amma read on its own, An-Nas last.
        for p in 582..<604 { s.markRead(page: p, day: d0) }
        XCTAssertEqual(s.markRead(page: 604, day: d0), .counted)
        XCTAssertEqual(s.khatmahsCompleted, 0)
        XCTAssertEqual(s.nextPage, 1, "the bookmark still follows the last page read")
    }

    func testLastGapCompletesKhatmahOnceEvenWhenItIsNotTheLastPage() {
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: d0.next))
        for page in 1..<604 where page != 100 { s.markRead(page: page, day: d0) }
        s.markRead(page: 99, day: d0.next)
        XCTAssertEqual(s.markRead(page: 604, day: d0.next), .completedWird)
        XCTAssertEqual(s.goalPagesRead, 604)
        XCTAssertEqual(s.goalPagesCovered, 603)
        XCTAssertEqual(s.khatmahsCompleted, 0)
        XCTAssertEqual(s.firstKhatmahGap, 100)
        XCTAssertFalse(WirdPlanner.khatmahProgress(for: s).isComplete)
        XCTAssertEqual(s.markRead(page: 100, day: d0.next), .completedKhatmah(wirdAlsoCompleted: false))
        XCTAssertEqual(s.markRead(page: 100, day: d0.next), .alreadyCounted)
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertNil(s.firstKhatmahGap)
        XCTAssertTrue(s.khatmahPages.isEmpty)
        XCTAssertTrue(WirdPlanner.khatmahProgress(for: s).isComplete)
    }

    /// However the round closes, the next one opens at al-Fatiha: it opened after the stretch skipped earlier,
    /// with everything before it unread.
    func testTheNextRoundOpensAtTheFirstPage() {
        var skipped = WirdState(goal: .daily(pages: 5))
        for page in 1...604 where !(50...55).contains(page) { skipped.markRead(page: page, day: d0) }
        var last = skipped, paper = skipped, house = skipped
        for page in 50...55 { last.markRead(page: page, day: d0.next) }
        XCTAssertEqual(last.khatmahsCompleted, 1)
        XCTAssertEqual(last.nextPage, 1)
        paper.markRead(page: 50, day: d0.next)
        XCTAssertEqual(paper.confirmPaperReading(on: d0.next), .completedKhatmah(wirdAlsoCompleted: false))
        XCTAssertEqual(paper.nextPage, 1)
        // Read for the house, a page leaves one's own place alone, except that one which closes the round.
        house.markRead(page: 30, day: d0.next)
        for page in 50...54 { house.markRead(page: page, day: d0.next, keepsBookmark: true) }
        XCTAssertEqual(house.nextPage, 31)
        house.markRead(page: 55, day: d0.next, keepsBookmark: true)
        XCTAssertEqual(house.khatmahsCompleted, 1)
        XCTAssertEqual(house.nextPage, 1)
    }

    func testPagesThatClosedAKhatmahAreReadAgainForTheNext() {
        var s = WirdState(goal: .daily(pages: 5))
        for page in 4...604 { s.markRead(page: page, day: d0) }
        for page in 1...3 { s.markRead(page: page, day: d0.next) }
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertFalse(s.isRead(1, on: d0.next), "the new khatmah hasn't got it")
        XCTAssertEqual(s.markRead(page: 1, day: d0.next, coversNewRound: true), .counted)
        XCTAssertTrue(s.isRead(1, on: d0.next))
        XCTAssertEqual(s.days[d0.next]?.pages, [1, 2, 3], "and the day counts it once")
        XCTAssertFalse(s.isRead(1, on: d0.adding(days: 2)))
    }

    /// Anything a person can do, in any order: undo gives back exactly what was there, and the numbers agree.
    func testNothingDoneInAnyOrderBreaksTheRecord() {
        var state = UInt64(20270208)
        func roll(_ n: Int) -> Int { state = state &* 6364136223846793005 &+ 1442695040888963407; return Int(state >> 33) % n }
        for run in 0..<12 {
            var s = WirdState(goal: run % 2 == 0 ? .daily(pages: 1 + roll(30)) : .khatmah(count: 1 + roll(3), start: d0, end: d0.adding(days: 28)))
            var today = d0
            _ = s.record(for: today)        // as the app does, before anything can be marked
            for _ in 0..<60 {
                switch roll(12) {
                case 0...5:
                    for page in s.nextPage..<min(605, s.nextPage + 1 + roll(40)) {
                        let before = s
                        if case .completedKhatmah = s.markRead(page: page, day: today, coversNewRound: roll(2) == 0) { continue }
                        guard let receipt = s.receipt(for: page, on: today, since: before) else { continue }
                        var back = s
                        back.takeBack(receipt)
                        let same = back.khatmahPages == before.khatmahPages && back.nextPage == before.nextPage
                            && back.goalPagesRead == before.goalPagesRead && back.days.keys == before.days.keys
                            && back.days.allSatisfy { $1.pages == before.days[$0]?.pages && $1.completedAt == before.days[$0]?.completedAt }
                            && back.goalPagesCovered(before: today) == before.goalPagesCovered(before: today)
                        XCTAssertTrue(same, "run \(run), page \(page)")
                    }
                case 6: today = today.adding(days: 1 + roll(3))
                case 7: today = today.previous        // the phone's clock put back
                case 8: s.setGoal(.daily(pages: 1 + roll(40)), today: today)
                case 9: s.setGoal(.khatmah(count: 1 + roll(2), start: today, end: today.adding(days: roll(29))), today: today)
                case 10: s.extendFinish(days: 7, today: today)
                default: _ = s.confirmPaperReading(on: today)
                }
                let record = s.record(for: today)
                XCTAssertTrue((0...Quran.pageCount).contains(record.target), "run \(run)")
                XCTAssertLessThan(s.khatmahPages.count, Quran.pageCount, "a whole round is closed at once, run \(run)")
                XCTAssertLessThanOrEqual(s.goalPagesCovered(before: today), s.goalPagesCovered, "run \(run)")
                XCTAssertEqual(Set(record.pages).count, record.pages.count, "a page counts once a day, run \(run)")
                XCTAssertLessThanOrEqual(s.streak(asOf: today), s.longestStreak(), "run \(run)")
            }
        }
    }

    func testReReadingCountsOnlyForTheDailyWirdAndReplanningUsesCoverage() {
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: d0.next))
        for page in 1...300 { s.markRead(page: page, day: d0) }
        let progress = WirdPlanner.khatmahProgress(for: s)
        for page in 1...300 { s.markRead(page: page, day: d0.next) }
        XCTAssertEqual(WirdPlanner.khatmahProgress(for: s), progress)
        XCTAssertEqual(s.goalPagesCovered(before: d0.next), 300)
        s.markRead(page: 301, day: d0.next)
        s.extendFinish(days: 1, today: d0.next)
        XCTAssertEqual(s.days[d0.next]?.target, 152)
        XCTAssertEqual(s.record(for: d0.next.next).target, 303)
    }

    func testReReadingTodayAfterAClosedRoundCoversTheNewRound() {
        // Paper closes the round today; Al-Fatiha, read earlier today, is read again for the new round. It must cover
        // the new round without a second count for today.
        var s = WirdState(goal: .daily(pages: 5))
        s.markRead(page: 1, day: d0)
        s.markRead(page: 604, day: d0)
        XCTAssertEqual(s.confirmPaperReading(), .completedKhatmah(wirdAlsoCompleted: false))
        let today = s.days[d0]?.pages
        XCTAssertEqual(s.markRead(page: 1, day: d0), .alreadyCounted, "a repeated tap is not a re-read")
        XCTAssertTrue(s.khatmahPages.isEmpty)
        XCTAssertEqual(s.markRead(page: 1, day: d0, coversNewRound: true), .counted)
        XCTAssertEqual(s.khatmahPages, [1])
        XCTAssertEqual(s.days[d0]?.pages, today)
        XCTAssertEqual(s.goalPagesCovered(before: d0.next), s.goalPagesCovered)
        XCTAssertEqual(s.markRead(page: 1, day: d0, coversNewRound: true), .alreadyCounted)
    }

    func testEidDaysWithoutTheAppKeepTheStreakAfterAFinishedKhatmah() {
        // Finish on the last day, then open the app on 1 and 4 Shawwal only.
        let end = d0.adding(days: 28)
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: end))
        var page = 1
        var day = d0
        while day <= end {
            let target = s.record(for: day).target
            for _ in 0..<target where page <= Quran.pageCount { s.markRead(page: page, day: day); page += 1 }
            day = day.next
        }
        XCTAssertEqual(s.goalRoundsCompleted, 1)
        XCTAssertEqual(s.streak(asOf: end), 29)
        _ = s.record(for: end.adding(days: 1))
        _ = s.record(for: end.adding(days: 4))
        XCTAssertEqual(s.streak(asOf: end.adding(days: 4)), 29, "days 2 and 3 of Shawwal had no goal to miss")
        XCTAssertEqual(s.longestStreak(), 29)
        // Under a live daily goal a skipped day still breaks it.
        var daily = WirdState(goal: .daily(pages: 1))
        daily.markRead(page: 1, day: d0)
        daily.markRead(page: 2, day: d0.adding(days: 2))
        XCTAssertEqual(daily.streak(asOf: d0.adding(days: 2)), 1)
    }

    /// Reads `perDay` pages a day from `from` through `to`, continuing from `page`.
    private func read(_ s: inout WirdState, from: DayKey, through to: DayKey, perDay: Int, page: inout Int) {
        var day = from
        while day <= to {
            for _ in 0..<perDay where page <= Quran.pageCount { s.markRead(page: page, day: day); page += 1 }
            day = day.next
        }
    }

    func testAnEarlyFinishBridgesTheUnopenedDaysBeforeTheDeadline() {
        // Finished on day 26 of 29; days 27–29 never opened.
        let end = d0.adding(days: 28)
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: end))
        var page = 1
        read(&s, from: d0, through: d0.adding(days: 24), perDay: 24, page: &page)   // 600 pages
        read(&s, from: d0.adding(days: 25), through: d0.adding(days: 25), perDay: 4, page: &page)
        XCTAssertEqual(s.goalRoundsCompleted, 1)
        _ = s.record(for: end.next)
        XCTAssertEqual(s.streak(asOf: end.next), 26)
    }

    func testStartingALightWirdAfterEidKeepsTheStreak() {
        // Finished on the last day, opened on 1 Shawwal, skipped the 2nd and 3rd, then chose «٥ صفحات يوميًا» on the
        // 4th.
        let end = d0.adding(days: 28)
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: end))
        var day = d0
        var page = 1
        while day <= end {
            let target = s.record(for: day).target
            for _ in 0..<target where page <= Quran.pageCount { s.markRead(page: page, day: day); page += 1 }
            day = day.next
        }
        _ = s.record(for: end.adding(days: 1))
        let fourth = end.adding(days: 4)
        s.setGoal(.daily(pages: 5), today: fourth)
        XCTAssertEqual(s.streak(asOf: fourth), 29)
        for p in 1...5 { s.markRead(page: p, day: fourth) }
        XCTAssertEqual(s.streak(asOf: fourth), 30)
        XCTAssertEqual(s.longestStreak(), 30)
    }

    func testALateFinishDoesNotForgiveTheDaysMissedOnTheWay() {
        // Unfinished at the deadline; a day after it skipped, then finished later.
        let end = d0.adding(days: 28)
        var s = WirdState(goal: .khatmah(count: 1, start: d0, end: end))
        var page = 1
        read(&s, from: d0, through: end, perDay: 20, page: &page)          // 580 pages
        read(&s, from: end.adding(days: 1), through: end.adding(days: 1), perDay: 12, page: &page)
        // end+2 never opened, though pages were still due.
        read(&s, from: end.adding(days: 3), through: end.adding(days: 3), perDay: 12, page: &page)
        XCTAssertEqual(s.goalRoundsCompleted, 1)
        XCTAssertLessThanOrEqual(s.streak(asOf: end.adding(days: 3)), 1, "the missed day after the deadline still breaks it")
    }

    func testPostponingAWeekCanBeUndone() {
        // Home's «تراجُع» after «تأجيل الختمة أسبوعًا» moves the finish back exactly.
        let goal = WirdGoal.khatmah(count: 1, start: d0, end: d0.adding(days: 28), deadline: .ramadan(year: 1448, extraDays: 0))
        var s = WirdState(goal: goal)
        for page in 1...40 { s.markRead(page: page, day: d0) }
        let target = s.record(for: d0.next).target
        s.extendFinish(days: 7, today: d0.next)
        XCTAssertLessThan(s.record(for: d0.next).target, target)
        s.extendFinish(days: -7, today: d0.next)
        XCTAssertEqual(s.goal, goal)
        XCTAssertEqual(s.record(for: d0.next).target, target)
    }

    func testRamadanStartsAFreshRoundAfterTheWarmUp() {
        var s = WirdState(goal: .daily(pages: 5))
        for page in 1...95 { s.markRead(page: page, day: d0) }
        XCTAssertEqual(s.nextPage, 96)
        s.startFreshRound()
        s.setGoal(.khatmah(count: 1, start: d0.next, end: d0.next), today: d0.next)
        XCTAssertEqual(s.nextPage, 1, "the Ramadan khatmah opens at Al-Fatiha")
        XCTAssertEqual(s.goalPagesCovered, 0)
        XCTAssertEqual(WirdPlanner.khatmahProgress(for: s).juzRead, 0)
        XCTAssertEqual(s.days[d0.next]?.target, 604)
        XCTAssertEqual(s.days[d0]?.pages.count, 95, "the warm-up days stay in the record")
        for page in 1..<604 { s.markRead(page: page, day: d0.next) }
        XCTAssertEqual(s.markRead(page: 604, day: d0.next), .completedKhatmah(wirdAlsoCompleted: true))
    }

    func testAPlanAlreadyStartedIsNotStartedAgain() {
        let plan = WirdGoal.khatmah(count: 1, start: d0, end: d0.adding(days: 28), deadline: .ramadan(year: 1448, extraDays: 0))
        XCTAssertFalse(WirdState(goal: .daily(pages: 5)).hasStarted(plan))
        // A khatmah of one's own running over 1 Ramadan is not Ramadan's.
        XCTAssertFalse(WirdState(goal: .khatmah(count: 1, start: d0.previous, end: d0.adding(days: 28))).hasStarted(plan))
        XCTAssertFalse(WirdState(goal: .khatmah(count: 2, start: d0, end: d0.adding(days: 28))).hasStarted(plan))
        var s = WirdState(goal: .daily(pages: 5))
        s.startFreshRound()
        s.setGoal(plan, today: d0)
        for page in 1...42 { s.markRead(page: page, day: d0) }
        XCTAssertTrue(s.hasStarted(plan))
        // Its finish moved a week since: still the same khatmah, with its 42 pages.
        s.extendFinish(days: 7, today: d0)
        XCTAssertNotEqual(s.goal, plan)
        XCTAssertTrue(s.hasStarted(plan))
    }

    func testAPrayerLoggedTheNextMorningCountsAndMendsNothing() {
        // Friday the app stayed closed; Saturday at 07:00 its Isha is ticked from the reminder.
        let friday = d0.next, saturday = d0.adding(days: 2)
        var s = WirdState(goal: .daily(pages: 1))
        s.markRead(page: 1, day: d0)
        s.markRead(page: 2, day: saturday)
        XCTAssertTrue(s.logPrayer(.isha, day: friday, today: saturday))
        XCTAssertEqual(s.days[friday]?.prayers, [.isha])
        XCTAssertFalse(s.logPrayer(.isha, day: friday, today: saturday), "never unticks")
        XCTAssertEqual(s.days[friday]?.prayers, [.isha])
        XCTAssertEqual(s.streak(asOf: saturday), 1, "a day missed stays missed")

        // The khatmah was finished on Saturday: Friday still had pages to read.
        var k = WirdState(goal: .khatmah(count: 1, start: d0, end: saturday))
        for page in 1...300 { k.markRead(page: page, day: d0) }
        for page in 301...604 { k.markRead(page: page, day: saturday) }
        let run = k.streak(asOf: saturday)
        XCTAssertTrue(k.logPrayer(.isha, day: friday, today: saturday))
        XCTAssertEqual(k.streak(asOf: saturday), run)
        XCTAssertGreaterThan(k.days[friday]?.target ?? 0, 0)
        // Asked on Sunday, after the finish: the same.
        var late = k
        late.days[friday] = nil
        XCTAssertTrue(late.logPrayer(.isha, day: friday, today: saturday.next))
        XCTAssertGreaterThan(late.days[friday]?.target ?? 0, 0)
        // A day after the finish had nothing set, so the tick doesn't end the run.
        XCTAssertTrue(k.logPrayer(.fajr, day: saturday.next, today: saturday.adding(days: 2)))
        XCTAssertEqual(k.days[saturday.next]?.target, 0)
        XCTAssertEqual(k.streak(asOf: saturday.adding(days: 2)), run)
    }

    func testPaperConfirmationOnlyCompletesOneRoundAndPersists() throws {
        var s = WirdState(goal: .khatmah(count: 2, start: d0, end: d0.next))
        s.markRead(page: 23, day: d0)
        XCTAssertEqual(s.confirmPaperReading(), .alreadyCounted)
        s.markRead(page: 604, day: d0)
        let record = s.days[d0]
        XCTAssertEqual(s.firstKhatmahGap, 1)
        XCTAssertEqual(s.confirmPaperReading(), .completedKhatmah(wirdAlsoCompleted: false))
        XCTAssertEqual(s.confirmPaperReading(), .alreadyCounted)
        XCTAssertEqual(s.days[d0], record)
        XCTAssertEqual(s.goalPagesRead, 2)
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertTrue(s.khatmahPages.isEmpty)
        s.markRead(page: 1, day: d0)
        s = try JSONDecoder().decode(WirdState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(s.goalRoundsCompleted, 1)
        XCTAssertEqual(s.goalPagesCovered, 605)
        XCTAssertEqual(WirdPlanner.khatmahProgress(for: s).juzRead, 30)
        XCTAssertEqual(s.record(for: d0.next).target, 603)
        s.setGoal(.khatmah(count: 1, start: d0.next, end: d0.next), today: d0.next)
        XCTAssertEqual(s.goalRoundsCompleted, 0)
        XCTAssertEqual(s.goalPagesCovered, 1)
        XCTAssertEqual(s.khatmahsCompleted, 1)
        XCTAssertEqual(s.days[d0.next]?.target, 603)
    }

    func testLegacyVolumeAndLifetimeRoundsDoNotInventCoverage() throws {
        var saved = WirdState(goal: .khatmah(count: 2, start: d0, end: d0.next))
        saved.markRead(page: 12, day: d0)
        saved.goalPagesRead = 700
        saved.khatmahsCompleted = 3
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        XCTAssertNotNil(json.removeValue(forKey: "goalRoundsStore"))
        var days = try XCTUnwrap(json["days"] as? [String: [String: Any]])
        XCTAssertNotNil(days[d0.description]?.removeValue(forKey: "newlyCoveredPages"))
        json["days"] = days
        let old = try JSONDecoder().decode(WirdState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.khatmahsCompleted, 3)
        XCTAssertEqual(old.goalPagesCovered, 1)
        XCTAssertEqual(old.khatmahPages, [12])
        XCTAssertEqual(old.goalPagesCovered(before: d0), 0)
    }

    func testStateSavedBeforeKhatmahPagesStillLoads() throws {
        var saved = WirdState(goal: .daily(pages: 5))
        saved.khatmahsCompleted = 2
        saved.markRead(page: 12, day: d0)
        // As written before the field existed: the same JSON without its key.
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        XCTAssertNotNil(json.removeValue(forKey: "khatmahPagesStore"))
        json.removeValue(forKey: "goalRoundsStore")
        let s = try JSONDecoder().decode(WirdState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(s.khatmahsCompleted, 2)
        XCTAssertTrue(s.khatmahPages.isEmpty)
    }

    func testTodaysTargetIsFixedWhenTheDayIsFirstOpened() {
        let goal = WirdGoal.khatmah(count: 1, start: d0, end: d0.adding(days: 29))
        var s = WirdState(goal: goal)
        XCTAssertNil(s.existingRecord(for: d0))
        XCTAssertEqual(s.record(for: d0).target, 20)
        XCTAssertNotNil(s.existingRecord(for: d0))
        for p in 1...40 { s.markRead(page: p, day: d0) }   // read double
        XCTAssertEqual(s.days[d0]?.target, 20)
        XCTAssertEqual(s.goalPagesRead, 40)
        XCTAssertEqual(s.record(for: d0.next).target, 19)   // 564 / 29 = 19.4
    }

    func testProgress() {
        var r = DayRecord(target: 4)
        XCTAssertEqual(r.progress, 0)
        r.pages = [1]
        XCTAssertEqual(r.progress, 0.25)
        r.pages = [1, 2, 3, 4, 5]
        XCTAssertEqual(r.progress, 1)
        XCTAssertTrue(r.isComplete)
        XCTAssertEqual(DayRecord(target: 0).progress, 1)
        XCTAssertFalse(DayRecord(target: 0).isComplete)
    }

    // MARK: Resets

    func testNewGoalRestartsThePlanButKeepsTodaysPages() {
        let goal = WirdGoal.khatmah(count: 1, start: d0, end: d0.adding(days: 29))
        var s = WirdState(goal: .daily(pages: 3))
        for p in 1...3 { s.markRead(page: p, day: d0) }
        s.markRead(page: 4, day: d0.previous)
        XCTAssertTrue(s.days[d0]!.isComplete)
        s.setGoal(goal, today: d0)
        XCTAssertEqual(s.goal, goal)
        XCTAssertEqual(s.goalPagesRead, 3)            // today's pages count towards the new goal
        XCTAssertEqual(s.days[d0]?.target, 20)
        XCTAssertFalse(s.days[d0]!.isComplete)        // 3 of 20 is no longer done
        XCTAssertNil(s.days[d0]?.completedAt)
        XCTAssertEqual(s.days[d0]?.pages, [1, 2, 3])
        XCTAssertEqual(s.record(for: d0.next).target, 21)   // 600 left / 29 days = 20.7
    }

    func testLighterGoalKeepsTodayDone() {
        var s = WirdState(goal: .daily(pages: 10))
        for p in 1...6 { s.markRead(page: p, day: d0) }
        XCTAssertFalse(s.days[d0]!.isComplete)
        s.setGoal(.daily(pages: 5), today: d0)
        XCTAssertTrue(s.days[d0]!.isComplete)
        XCTAssertEqual(s.goalPagesRead, 6)
        XCTAssertEqual(s.markRead(page: 7, day: d0), .counted)
    }

    func testNewGoalOnAFreshDay() {
        var s = WirdState(goal: .daily(pages: 3))
        s.markRead(page: 1, day: d0.previous)
        s.setGoal(.daily(pages: 8), today: d0)
        XCTAssertEqual(s.goalPagesRead, 0)
        XCTAssertEqual(s.days[d0]?.target, 8)
        XCTAssertEqual(s.days[d0.previous]?.target, 3)   // past days keep their own targets
    }

    func testTheWirdDayResetsAtTheChosenMinute() {
        let tz = TimeZone(identifier: "Asia/Riyadh")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let clock = WirdClock(timeZone: tz, resetMinute: 4 * 60 + 50)   // Fajr at 04:50
        func at(_ h: Int, _ m: Int, dayOffset: Int = 1) -> Date {
            cal.date(from: DateComponents(year: 2027, month: 2, day: 8 + dayOffset, hour: h, minute: m))!
        }
        // Read the evening of the 8th and again at 1am: one wird day.
        var s = WirdState(goal: .daily(pages: 2))
        s.markRead(page: 1, day: clock.day(for: at(22, 0, dayOffset: 0)))
        XCTAssertEqual(s.markRead(page: 2, day: clock.day(for: at(1, 0))), .completedWird)
        XCTAssertEqual(s.days[d0]?.pages, [1, 2])
        XCTAssertEqual(clock.day(for: at(4, 49)), d0)
        XCTAssertEqual(clock.day(for: at(4, 50)), d0.next)
        XCTAssertEqual(clock.start(of: d0.next), at(4, 50))
        // Midnight reset by default; out-of-range minutes clamp to the day.
        XCTAssertEqual(WirdClock(timeZone: tz).day(for: at(0, 0)), d0.next)
        XCTAssertEqual(WirdClock(timeZone: tz, resetMinute: -30).resetMinute, 0)
        XCTAssertEqual(WirdClock(timeZone: tz, resetMinute: 3000).resetMinute, 23 * 60 + 59)
    }

    func testToggles() {
        var s = WirdState(goal: .daily(pages: 3))
        s.togglePrayer(.fajr, day: d0)
        s.togglePrayer(.maghrib, day: d0)
        s.togglePrayer(.fajr, day: d0)
        XCTAssertEqual(s.days[d0]?.prayers, [.maghrib])
        s.toggleNightDeed(.qiyam, day: d0)
        s.toggleNightDeed(.qiyam, day: d0)
        XCTAssertEqual(s.days[d0]?.night, [])
        // Toggling creates the day with its target, so it isn't a 0-target "rest" day.
        XCTAssertEqual(s.days[d0]?.target, 3)
        s.toggleShawwalFast(0, hijriYear: 1448)
        s.toggleShawwalFast(5, hijriYear: 1448)
        s.toggleShawwalFast(0, hijriYear: 1449)
        s.toggleShawwalFast(0, hijriYear: 1448)
        XCTAssertEqual(s.shawwalFasts, [1448: [5], 1449: [0]])
    }

    func testReadingASuraAgainAddsToTheDayAndNeverUndoesTheKhatmah() {
        // «قراءة السورة من جديد» clears only the cards; the page then comes back through markRead.
        let friday = DayKey(year: 2027, month: 2, day: 19)
        var state = WirdState(goal: .daily(pages: 5))
        for page in 1...10 { state.markRead(page: page, day: friday.previous) }
        let covered = state.khatmahPages
        // Read again the next day: today's reading grows, the round's coverage stays as it was.
        XCTAssertEqual(state.markRead(page: 3, day: friday, coversNewRound: true), .counted)
        XCTAssertEqual(state.days[friday]?.pages, [3])
        XCTAssertEqual(state.khatmahPages, covered)
        // Twice on the same day counts once.
        XCTAssertEqual(state.markRead(page: 3, day: friday, coversNewRound: true), .alreadyCounted)
        XCTAssertEqual(state.days[friday]?.pages, [3])
        XCTAssertEqual(state.khatmahPages, covered)
    }
}
