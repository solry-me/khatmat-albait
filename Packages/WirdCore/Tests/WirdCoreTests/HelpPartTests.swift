import XCTest
@testable import WirdCore

/// «أساعد»: a part no one holds comes before a relative's part (r36 #5).
final class HelpPartTests: XCTestCase {
    private func house(_ edit: (inout [JuzSlot]) -> Void) -> ReadingCircle {
        let members = ["me", "m2", "m3"].map { CircleMember(id: $0, name: $0, todayPages: 0, todayTarget: 0, streak: 0) }
        var slots = KhatmahSplit.assign(memberIDs: members.map(\.id))
        // My parts (1–10) are all read.
        for i in slots.indices where slots[i].memberID == "me" { slots[i].done = true }
        edit(&slots)
        return ReadingCircle(id: "h", name: "h", code: "", members: members, khatmah: slots)
    }

    func testPrefersAFreePartOverARelativesEarlierPart() {
        let circle = house { $0[18].memberID = nil }      // part 19 released; part 11 still held
        XCTAssertEqual(circle.helpPart(for: "me")?.juz, 19)
        XCTAssertEqual(circle.freeParts.map(\.juz), [19])
    }

    func testOffersAHeldPartOnlyWhenNoneIsFree() {
        let circle = house { _ in }
        XCTAssertEqual(circle.helpPart(for: "me")?.juz, 11)
        XCTAssertEqual(circle.helpPart(for: "me")?.memberID, "m2")
        XCTAssertTrue(circle.freeParts.isEmpty)
    }

    func testAFinishedFreePartIsNotOffered() {
        let circle = house { $0[18].memberID = nil; $0[18].done = true }
        XCTAssertEqual(circle.helpPart(for: "me")?.juz, 11)
        XCTAssertTrue(circle.freeParts.isEmpty)
    }

    func testNothingLeft() {
        let circle = house { slots in for i in slots.indices { slots[i].done = true } }
        XCTAssertNil(circle.helpPart(for: "me"))
    }
}
