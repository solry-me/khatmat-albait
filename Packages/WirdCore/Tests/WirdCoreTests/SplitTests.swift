import XCTest
@testable import WirdCore

/// «٤ صفحات بعد كل صلاة»: a day's pages spread over the prayers the reader chose.
final class PrayerSplitTests: XCTestCase {
    /// Every subset of the five prayers, including the empty one.
    let subsets: [Set<PrayerSlot>] = (0..<32).map { mask in
        Set(PrayerSlot.obligatory.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element))
    }

    func testSumsToTheTargetWithNoNegativesForEveryChoice() {
        for pages in 1...120 {
            for slots in subsets {
                let split = WirdPlanner.prayerSplit(pages, over: slots)
                let chosen = slots.isEmpty ? Set(PrayerSlot.obligatory) : slots
                XCTAssertEqual(split.count, 5)
                XCTAssertEqual(split.reduce(0, +), pages, "\(pages) over \(slots)")
                XCTAssertTrue(split.allSatisfy { $0 >= 0 }, "\(pages) over \(slots): \(split)")
                let parts = zip(PrayerSlot.obligatory, split)
                // Nothing after a prayer that wasn't chosen.
                XCTAssertTrue(parts.allSatisfy { chosen.contains($0.0) || $0.1 == 0 }, "\(split)")
                // As even as possible, the bigger parts earlier in the day.
                let used = parts.filter { chosen.contains($0.0) }.map(\.1)
                XCTAssertLessThanOrEqual(used.max()! - used.min()!, 1, "\(split)")
                XCTAssertEqual(used, used.sorted(by: >), "\(split)")
            }
        }
    }

    func testNothingToRead() {
        for slots in subsets {
            XCTAssertEqual(WirdPlanner.prayerSplit(0, over: slots), [0, 0, 0, 0, 0])
            XCTAssertEqual(WirdPlanner.prayerSplit(-4, over: slots), [0, 0, 0, 0, 0])
        }
    }

    func testFewerPagesThanPrayers() {
        XCTAssertEqual(WirdPlanner.prayerSplit(3), [1, 1, 1, 0, 0])
        XCTAssertEqual(WirdPlanner.prayerSplit(1, over: [.asr, .isha]), [0, 0, 1, 0, 0])
    }

    func testRamadanExtrasAloneFallBackToTheFive() {
        XCTAssertEqual(WirdPlanner.prayerSplit(20, over: [.taraweeh]), [4, 4, 4, 4, 4])
        XCTAssertEqual(WirdPlanner.prayerSplit(21, over: [.taraweeh, .qiyam]), [5, 4, 4, 4, 4])
        // Extras alongside a chosen prayer are ignored, not counted as parts.
        XCTAssertEqual(WirdPlanner.prayerSplit(9, over: [.dhuhr, .qiyam]), [0, 9, 0, 0, 0])
    }

    func testAnyNumberOfParts() {
        for parts in 1...10 {
            for pages in 0...50 {
                let split = WirdPlanner.prayerSplit(pages, parts: parts)
                XCTAssertEqual(split.count, parts)
                XCTAssertEqual(split.reduce(0, +), pages)
                XCTAssertLessThanOrEqual(split.max()! - split.min()!, 1)
            }
        }
        XCTAssertEqual(WirdPlanner.prayerSplit(10, parts: 0), [])
        XCTAssertEqual(WirdPlanner.prayerSplit(10, parts: -2), [])
    }
}

/// A family khatmah: the 30 juz shared out between the members.
final class JuzAssignmentTests: XCTestCase {
    func members(_ n: Int) -> [String] { (0..<n).map { "m\($0)" } }

    /// Checks the rules for any family size and returns how many juz each member got.
    @discardableResult
    func checkAssignment(_ ids: [String], file: StaticString = #filePath, line: UInt = #line) -> [Int] {
        let slots = KhatmahSplit.assign(memberIDs: ids)
        // Every juz exactly once, in order, none done yet.
        XCTAssertEqual(slots.map(\.juz), Array(1...30), file: file, line: line)
        XCTAssertEqual(Set(slots.map(\.id)).count, 30, file: file, line: line)
        XCTAssertTrue(slots.allSatisfy { !$0.done }, file: file, line: line)
        // Every juz goes to a member of this family.
        XCTAssertTrue(slots.allSatisfy { $0.memberID.map { ids.contains($0) } ?? false }, file: file, line: line)
        // Balanced: shares differ by at most one juz, larger shares first.
        let counts = ids.map { id in slots.filter { $0.memberID == id }.count }
        XCTAssertLessThanOrEqual(counts.max()! - counts.min()!, 1, "\(counts)", file: file, line: line)
        XCTAssertEqual(counts, counts.sorted(by: >), file: file, line: line)
        // Each member reads one unbroken stretch, in member order.
        let order = slots.compactMap(\.memberID)
        let runs = order.enumerated().filter { $0.offset == 0 || order[$0.offset - 1] != $0.element }.map(\.element)
        XCTAssertEqual(runs, ids.filter { id in counts[ids.firstIndex(of: id)!] > 0 }, file: file, line: line)
        return counts
    }

    func testNobodyYet() {
        let slots = KhatmahSplit.assign(memberIDs: [])
        XCTAssertEqual(slots.map(\.juz), Array(1...30))
        XCTAssertTrue(slots.allSatisfy { $0.memberID == nil && !$0.done })
    }

    func testOneMemberReadsEverything() {
        XCTAssertEqual(checkAssignment(["me"]), [30])
    }

    func testSevenMembers() {
        XCTAssertEqual(checkAssignment(members(7)), [5, 5, 4, 4, 4, 4, 4])
        let slots = KhatmahSplit.assign(memberIDs: members(7))
        XCTAssertEqual(slots.filter { $0.memberID == "m0" }.map(\.juz), [1, 2, 3, 4, 5])
        XCTAssertEqual(slots.filter { $0.memberID == "m6" }.map(\.juz), [27, 28, 29, 30])
    }

    func testThirtyOneMembersLeaveOneWithoutAJuz() {
        let counts = checkAssignment(members(31))
        XCTAssertEqual(counts.prefix(30), ArraySlice(repeating: 1, count: 30))
        XCTAssertEqual(counts.last, 0)
    }

    func testEveryFamilySize() {
        for n in 1...40 { checkAssignment(members(n)) }
        XCTAssertEqual(checkAssignment(members(30)), Array(repeating: 1, count: 30))
        XCTAssertEqual(checkAssignment(members(4)), [8, 8, 7, 7])
    }

    func testFamilyCounts() {
        let a = CircleMember(id: "a", name: "أ", todayPages: 20, todayTarget: 20, streak: 3)
        let b = CircleMember(id: "b", name: "ب", todayPages: 25, todayTarget: 20, streak: 0)
        let c = CircleMember(id: "c", name: "ج", todayPages: 5, todayTarget: 20, streak: 1)
        let d = CircleMember(id: "d", name: "د", todayPages: 4, todayTarget: 0, streak: 0)   // nothing set today
        XCTAssertEqual([a, b, c, d].map(\.isDoneToday), [true, true, false, false])
        XCTAssertEqual([a, b, c, d].map(\.progress), [1, 1, 0.25, 0])
        var slots = KhatmahSplit.assign(memberIDs: ["a", "b", "c", "d"])
        for i in [0, 1, 29] { slots[i].done = true }
        let circle = ReadingCircle(id: "x", name: "البيت", code: "K7Q2MXAF", members: [a, b, c, d], khatmah: slots)
        XCTAssertEqual(circle.doneTodayCount, 2)
        XCTAssertEqual(circle.juzDoneCount, 3)
    }

    func testInviteCodesAvoidLookAlikes() {
        for _ in 0..<200 {
            let code = KhatmahSplit.makeCode()
            XCTAssertEqual(code.count, 8)
            XCTAssertTrue(code.allSatisfy { "ABCDEFGHJKMNPQRSTUVWXYZ23456789".contains($0) }, code)
        }
        XCTAssertEqual(KhatmahSplit.makeCode(length: 4).count, 4)
    }

    // MARK: Pages set by hand

    func testSharesGiveExactlyThePagesTheyWereSetFor() {
        let shares: [PrayerSlot: Int] = [.fajr: 10, .dhuhr: 1, .asr: 1, .maghrib: 1, .isha: 1]
        XCTAssertEqual(WirdPlanner.prayerSplit(14, over: Set(PrayerSlot.obligatory), shares: shares), [10, 1, 1, 1, 1])
        // Another day's total keeps the proportions, whole pages, and loses none.
        XCTAssertEqual(WirdPlanner.prayerSplit(7, over: Set(PrayerSlot.obligatory), shares: shares), [5, 1, 1, 0, 0])
        for pages in 0...70 {
            let split = WirdPlanner.prayerSplit(pages, over: Set(PrayerSlot.obligatory), shares: shares)
            XCTAssertEqual(split.reduce(0, +), pages)
            XCTAssertTrue(split.allSatisfy { $0 >= 0 })
        }
    }

    func testSharesOfPrayersNotReadAfterAreIgnored() {
        XCTAssertEqual(WirdPlanner.prayerSplit(6, over: [.fajr, .isha], shares: [.fajr: 2, .asr: 9, .isha: 1]), [4, 0, 0, 0, 2])
        // Shares that name none of the prayers left (they've all passed) fall back to an even split.
        XCTAssertEqual(WirdPlanner.prayerSplit(4, over: [.maghrib, .isha], shares: [.fajr: 4]), [0, 0, 0, 2, 2])
    }

    func testChangingOnePrayer() {
        // A daily goal is the sum of its prayers.
        XCTAssertEqual(WirdPlanner.split([1, 1, 1, 1, 1], changing: 0, by: 9, keepsTotal: false), [10, 1, 1, 1, 1])
        XCTAssertEqual(WirdPlanner.split([1, 1, 1, 1, 1], changing: 2, by: -1, keepsTotal: false), [1, 1, 0, 1, 1])
        XCTAssertEqual(WirdPlanner.split([1, 0, 0, 0, 0], changing: 0, by: -1, keepsTotal: false), [1, 0, 0, 0, 0], "never an empty day")
        XCTAssertEqual(WirdPlanner.split([600, 1, 1, 1, 0], changing: 4, by: 9, keepsTotal: false), [600, 1, 1, 1, 1], "one mushaf a day")
        XCTAssertEqual(WirdPlanner.split([0, 1, 0, 0, 0], changing: 0, by: -3, keepsTotal: false), [0, 1, 0, 0, 0])
        // A khatmah's day keeps its total: the page comes from the fullest prayer, or goes to the lightest.
        XCTAssertEqual(WirdPlanner.split([5, 4, 4, 4, 4], changing: 0, by: 1, keepsTotal: true), [6, 4, 4, 4, 3])
        XCTAssertEqual(WirdPlanner.split([5, 4, 4, 4, 4], changing: 0, by: -5, keepsTotal: true).reduce(0, +), 21)
        XCTAssertEqual(WirdPlanner.split([5, 4, 4, 4, 4], changing: 0, by: -5, keepsTotal: true)[0], 0)
        XCTAssertEqual(WirdPlanner.split([21, 0, 0, 0, 0], changing: 0, by: 1, keepsTotal: true), [21, 0, 0, 0, 0])
        XCTAssertEqual(WirdPlanner.split([21, 0, 0, 0, 0], changing: 0, by: -1, keepsTotal: true), [20, 1, 0, 0, 0])
    }

    func testSettingPagesByHandIsSavedAndAnEvenSplitIsNot() throws {
        var s = AppSettings()
        s.setPages([10, 0, 1, 1, 2])
        XCTAssertEqual(s.readingSlots, [.fajr, .asr, .maghrib, .isha])
        XCTAssertEqual(s.shares, [.fajr: 10, .asr: 1, .maghrib: 1, .isha: 2])
        let back = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
        s.setPages([2, 1, 1, 1, 1])
        XCTAssertNil(s.prayerShares)
        XCTAssertNil(s.readingPrayers)
        let before = s
        s.setPages([0, 0, 0, 0, 0])
        XCTAssertEqual(s, before, "a day with nothing after any prayer isn't a split")
    }

    /// Ramadan's plan set by hand, then a page added to the warm-up's Fajr: Isha had only rounded to none there.
    func testAPrayerRoundedToNoneKeepsItsPlaceInTheReading() {
        var s = AppSettings()
        s.setPages([9, 3, 3, 3, 3])
        func split(_ pages: Int) -> [Int] { WirdPlanner.prayerSplit(pages, over: s.readingSlots, shares: s.shares) }
        XCTAssertEqual(split(5), [2, 1, 1, 1, 0])
        s.setPages([3, 1, 1, 1, 0], from: split(5))
        XCTAssertEqual(split(6), [3, 1, 1, 1, 0], "exactly what was set")
        XCTAssertGreaterThan(split(21)[4], 0, "and Isha is still in Ramadan's days")
        XCTAssertEqual(split(21).reduce(0, +), 21)
        // Taken to none by hand, it does leave.
        s.setPages([9, 3, 3, 3, 1])
        s.setPages([9, 3, 3, 3, 0], from: split(19))
        XCTAssertFalse(s.readingSlots.contains(.isha))
        XCTAssertEqual(split(21)[4], 0)
    }

    func testEverySmallDayKeepsWhatWasSet() {
        for base in [[9, 3, 3, 3, 3], [1, 1, 1, 1, 17], [2, 5, 5, 5, 4], [20, 1, 0, 0, 0]] {
            for pages in 1...12 {
                var s = AppSettings()
                s.setPages(base)
                let shown = WirdPlanner.prayerSplit(pages, over: s.readingSlots, shares: s.shares)
                for i in 0..<5 {
                    var t = s
                    let set = WirdPlanner.split(shown, changing: i, by: 1, keepsTotal: false)
                    t.setPages(set, from: shown)
                    XCTAssertEqual(WirdPlanner.prayerSplit(pages + 1, over: t.readingSlots, shares: t.shares), set, "\(base) \(pages) \(i)")
                }
            }
        }
    }
}
