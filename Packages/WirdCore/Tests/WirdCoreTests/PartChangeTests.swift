import XCTest
@testable import WirdCore

/// A change to a part of the family's khatmah: shown at once, and taken back when the server refuses it.
final class PartChangeTests: XCTestCase {
    /// Three members: parts 1 to 10 are mine, 11 to 20 of "m2", 21 to 30 of "m3". Round 2 is open.
    private func house(_ edit: (inout [JuzSlot]) -> Void = { _ in }) -> ReadingCircle {
        let members = ["me", "m2", "m3"].map { CircleMember(id: $0, name: $0, todayPages: 0, todayTarget: 0, streak: 0) }
        var slots = KhatmahSplit.assign(memberIDs: members.map(\.id))
        edit(&slots)
        return ReadingCircle(id: "h", name: "h", code: "K7Q2MXAF", members: members, khatmah: slots, khatmahsCompleted: 2)
    }
    private func change(_ juz: Int, _ kind: PartChange.Kind, round: Int = 2) -> PartChange { PartChange(juz: juz, round: round, kind: kind) }

    /// Applies it, checks the part, and checks that a refusal puts the house back exactly.
    private func assertShown(_ change: PartChange, in start: ReadingCircle, holder: String?, done: Bool, line: UInt = #line) {
        var house = start
        XCTAssertTrue(house.apply(change, by: "me", finishesRound: false), line: line)
        XCTAssertEqual(house.khatmah[change.juz - 1], JuzSlot(juz: change.juz, memberID: holder, done: done), line: line)
        XCTAssertEqual(house.khatmah.filter { $0.juz != change.juz }, start.khatmah.filter { $0.juz != change.juz }, line: line)
        XCTAssertTrue(house.revert(change, by: "me"), line: line)
        XCTAssertEqual(house, start, line: line)
    }
    private func assertIgnored(_ change: PartChange, in start: ReadingCircle, line: UInt = #line) {
        var house = start
        XCTAssertFalse(house.apply(change, by: "me", finishesRound: true), line: line)
        XCTAssertEqual(house, start, line: line)
    }

    func testARefusalSpeaksOfARelativeOnlyWhenOneHoldsThePart() {
        XCTAssertTrue(house().isWithRelative(change(11, .set(done: true)), me: "me"), "mine when ticked, theirs now")
        XCTAssertFalse(house().isWithRelative(change(1, .take(from: "m2")), me: "me"), "taken, and only the reply was lost")
        XCTAssertFalse(house { $0[10].memberID = nil }.isWithRelative(change(11, .release), me: "me"), "given back, and only the reply was lost")
        // The khatmah's last tick, its reply lost: the server is in the next round, whose part 11 is a relative's.
        XCTAssertFalse(house().isWithRelative(change(11, .set(done: true), round: 1), me: "me"))
    }

    func testEachChangeShowsAndARefusalTakesItBack() {
        assertShown(change(3, .set(done: true)), in: house(), holder: "me", done: true)
        assertShown(change(3, .set(done: false)), in: house { $0[2].done = true }, holder: "me", done: false)
        assertShown(change(12, .take(from: "m2")), in: house(), holder: "me", done: false)
        assertShown(change(12, .take(from: nil)), in: house { $0[11].memberID = nil }, holder: "me", done: false)
        assertShown(change(3, .release), in: house(), holder: nil, done: false)
    }

    func testOnlyMyOwnPartIsTickedOrGivenBack() {
        assertIgnored(change(12, .set(done: true)), in: house())
        assertIgnored(change(12, .release), in: house())
        assertIgnored(change(3, .release), in: house { $0[2].done = true })
    }

    func testAPartThatHasMovedOrBeenReadIsNotTaken() {
        assertIgnored(change(12, .take(from: "m3")), in: house())
        assertIgnored(change(12, .take(from: nil)), in: house())
        assertIgnored(change(12, .take(from: "m2")), in: house { $0[11].done = true })
    }

    func testAChangeBelongsToItsOwnRound() {
        for kind in [PartChange.Kind.set(done: true), .release, .take(from: "me")] {
            assertIgnored(change(3, kind, round: 1), in: house())
            assertIgnored(change(3, kind, round: 3), in: house())
        }
        var next = house()
        XCTAssertFalse(next.revert(change(3, .release, round: 1), by: "me"))
        XCTAssertEqual(next, house())
    }

    func testARefusalLeavesWhatHasChangedSince() {
        // Someone else holds it by now, or the tick was already taken back here.
        var taken = house { $0[11].memberID = "m3" }
        XCTAssertFalse(taken.revert(change(12, .take(from: "m2")), by: "me"))
        XCTAssertEqual(taken.khatmah[11].memberID, "m3")
        var unticked = house()
        XCTAssertFalse(unticked.revert(change(3, .set(done: true)), by: "me"))
        XCTAssertFalse(unticked.khatmah[2].done)
    }

    /// Taken from m2, who left while it waited: the part isn't shown with someone no longer in the house.
    func testARefusedTakeFromSomeoneWhoLeftIsNoOnes() {
        var house = house()
        XCTAssertTrue(house.apply(change(12, .take(from: "m2")), by: "me", finishesRound: false))
        house.members.removeAll { $0.id == "m2" }
        XCTAssertTrue(house.revert(change(12, .take(from: "m2")), by: "me"))
        XCTAssertEqual(house.khatmah[11], JuzSlot(juz: 12, memberID: nil, done: false))
    }

    /// Refused because the part had gone to a relative, a tick is worth taking the part back for, unless its reader
    /// has changed their mind since. Pressing «take» on it first isn't that.
    func testATickStandsUnlessItsReaderTookItBack() {
        let tick = change(3, .set(done: true))
        XCTAssertTrue(tick.stands(after: [tick]))
        XCTAssertTrue(tick.stands(after: [tick, change(3, .take(from: "m2"))]))
        XCTAssertTrue(tick.stands(after: [tick, change(4, .release), change(4, .set(done: false))]))
        XCTAssertFalse(tick.stands(after: [tick, change(3, .set(done: false))]))
        XCTAssertFalse(tick.stands(after: [tick, change(3, .take(from: "m2")), change(3, .release)]))
        XCTAssertFalse(change(3, .set(done: false)).stands(after: []))
    }

    func testTheLastTickFinishesTheRoundOnlyInAHouseOnThisPhoneAlone() {
        let almost = house { slots in for i in slots.indices where i != 2 { slots[i].done = true } }
        var alone = almost
        XCTAssertTrue(alone.apply(change(3, .set(done: true)), by: "me", finishesRound: true))
        XCTAssertEqual(alone.khatmahsCompleted, 3)
        XCTAssertEqual(alone.juzDoneCount, 0)
        // With a server nothing is announced until it agrees.
        var shared = almost
        XCTAssertTrue(shared.apply(change(3, .set(done: true)), by: "me", finishesRound: false))
        XCTAssertEqual(shared.khatmahsCompleted, 2)
        XCTAssertEqual(shared.juzDoneCount, 30)
        XCTAssertTrue(shared.revert(change(3, .set(done: true)), by: "me"))
        XCTAssertEqual(shared, almost)
    }

    // MARK: What a part holds

    func testAJuzHoldsItsOwnVersesAndSuras() {
        let quran = Quran.shared
        let verses = (1...Quran.pageCount).flatMap(quran.verses(onPage:))
        let byJuz = Dictionary(grouping: verses, by: quran.juz(of:))
        for juz in 1...Quran.juzCount {
            let own = byJuz[juz] ?? []
            XCTAssertEqual(quran.verseCount(inJuz: juz), own.count, "juz \(juz)")
            XCTAssertEqual(quran.suras(inJuz: juz), own.first!.sura...own.last!.sura, "juz \(juz)")
        }
        XCTAssertEqual(quran.suras(inJuz: 30), 78...114)
        XCTAssertEqual((1...Quran.juzCount).reduce(0) { $0 + quran.verseCount(inJuz: $1) }, Quran.verseCount)
    }
}
