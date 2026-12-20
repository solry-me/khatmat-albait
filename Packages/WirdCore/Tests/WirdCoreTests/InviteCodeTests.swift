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

    func testLookAlikeCharactersAreNotValid() {
        XCTAssertFalse(InviteCode.isValid("K7Q2MXA0"))
        XCTAssertFalse(InviteCode.isValid("K7Q2MXAI"))
        XCTAssertTrue(InviteCode.isValid("K7Q2MXAF"))
    }
}
