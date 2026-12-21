import XCTest
@testable import WirdCore

final class ClippedTextTests: XCTestCase {
    func testCountsScalarsLikeTheServer() {
        let vowelled = String(repeating: "مُحَمَّد ", count: 12)          // 12 × 9 scalars
        let cut = vowelled.clipped(toScalars: 80)
        XCTAssertLessThanOrEqual(cut.unicodeScalars.count, 80)
        XCTAssertTrue(vowelled.hasPrefix(cut))
        XCTAssertFalse(cut.hasSuffix(" "))
        // Never a letter without its marks: the cut ends on a whole character.
        XCTAssertEqual(cut.count, Array(cut).count)
        XCTAssertEqual(String(cut.unicodeScalars.suffix(1)), "د")
    }

    func testEmojiStaysWhole() {
        let family = "👨‍👩‍👧‍👦"                                          // 7 scalars
        XCTAssertEqual(("بيت " + family).clipped(toScalars: 9), "بيت")
        XCTAssertEqual(("بيت " + family).clipped(toScalars: 11), "بيت " + family)
    }

    func testWhitespaceOnlyIsEmpty() {
        XCTAssertEqual("   \n ".clipped(toScalars: 60), "")
        XCTAssertEqual("  عائلة أبي خالد  ".clipped(toScalars: 60), "عائلة أبي خالد")
    }
}
