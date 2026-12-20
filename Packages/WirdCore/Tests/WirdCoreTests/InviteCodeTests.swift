import XCTest
@testable import WirdCore

final class InviteCodeTests: XCTestCase {
    /// The exact shape of `Copy.Circle.inviteMessage`.
    private let invitation = "دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا في رمضان 🤍 الرمز: K7Q2MXAF — khatmatalbait://join/K7Q2MXAF"

    func testWholeInvitationGivesItsCode() {
        XCTAssertEqual(InviteCode.extract(from: invitation), "K7Q2MXAF")
        XCTAssertFalse(InviteCode.isUnreadablePaste(invitation))
    }

    func testInvitationWithoutLinkUsesTheLabel() {
        XCTAssertEqual(InviteCode.extract(from: "دعوة للانضمام إلى بيتنا 🤍 الرمز: K7Q2 MXAF"), "K7Q2MXAF")
    }

    func testLinkAloneAndGroupedCode() {
        XCTAssertEqual(InviteCode.extract(from: "khatmatalbait://join/k7q2mxaf"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.extract(from: "k7q2-mxaf"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.extract(from: "K7Q2 MXAF"), "K7Q2MXAF")
    }

    func testArabicIndicDigitsBecomeTheCodesDigits() {
        XCTAssertEqual(InviteCode.extract(from: "K٧Q٢MXAF"), "K7Q2MXAF")
        XCTAssertTrue(InviteCode.isValid(InviteCode.extract(from: "K٧Q٢MXAF")))
    }

    func testTypingStaysPartialAndNeverTakesArabicLetters() {
        XCTAssertEqual(InviteCode.extract(from: "K7Q"), "K7Q")
        XCTAssertFalse(InviteCode.isValid("K7Q"))
        XCTAssertEqual(InviteCode.extract(from: "دعوة"), "")
    }

    func testSentenceWithoutCodeIsFlagged() {
        XCTAssertTrue(InviteCode.isUnreadablePaste("دعوة للانضمام إلى بيتنا في «ختمة البيت»"))
        XCTAssertFalse(InviteCode.isUnreadablePaste("K7Q2"))   // still typing, not a paste
    }

    func testCircledNumberDoesNotCrash() {
        // «⑩» has the whole-number value 10 (r37 #4).
        XCTAssertEqual(InviteCode.extract(from: "⑩ الرمز: K7Q2MXAF"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.extract(from: "½ ⑩ ٣"), "")
    }

    func testLabelAndLinkMustAgree() {
        // A forwarded message whose link belongs to another house (r37 #1).
        let mixed = "الرمز: K7Q2MXAF — khatmatalbait://join/ABCDEFGH"
        XCTAssertEqual(InviteCode.read(mixed), .unreadable)
        XCTAssertTrue(InviteCode.isUnreadablePaste(mixed))
    }

    func testOverlongCodesAreNeverCutShort() {
        XCTAssertEqual(InviteCode.read("الرمز: K7Q2MXAF9"), .unreadable)
        XCTAssertEqual(InviteCode.read("khatmatalbait://join/K7Q2MXAF9"), .unreadable)
        // Typed: the ninth character shows, and Join stays off.
        XCTAssertEqual(InviteCode.extract(from: "K7Q2MXAF9"), "K7Q2MXAF9")
        XCTAssertFalse(InviteCode.isValid("K7Q2MXAF9"))
    }

    func testOneCodeInAnotherMessage() {
        XCTAssertEqual(InviteCode.extract(from: "انضمّوا لبيتنا K7Q2 MXAF"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.read("بيتنا K7Q2MXAF وبيتهم M3R8KQPT"), .unreadable)
    }

    func testLookAlikeCharactersAreNotValid() {
        XCTAssertFalse(InviteCode.isValid("K7Q2MXA0"))
        XCTAssertFalse(InviteCode.isValid("K7Q2MXAI"))
        XCTAssertTrue(InviteCode.isValid("K7Q2MXAF"))
    }
}
