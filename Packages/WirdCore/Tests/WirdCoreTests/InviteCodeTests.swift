import XCTest
@testable import WirdCore

final class InviteCodeTests: XCTestCase {
    /// The two exact shapes of `Copy.Circle.inviteMessage`: before the invitation page is published, and after.
    private let invitation = "دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا في رمضان 🤍 الرمز: K7Q2MXAF — khatmatalbait://join/K7Q2MXAF"

    private let page = "https://solry-me.github.io/khatmat-albait/join.html"
    private var pageInvitation: String {
        "دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا في رمضان 🤍\nالرمز: K7Q2MXAF\n\(page)#K7Q2MXAF"
    }

    func testWholeInvitationGivesItsCode() {
        for message in [invitation, pageInvitation] {
            XCTAssertEqual(InviteCode.extract(from: message), "K7Q2MXAF")
            XCTAssertFalse(InviteCode.isUnreadablePaste(message))
        }
        // As WhatsApp copies several messages at once: a date, a name and other words around it.
        XCTAssertEqual(InviteCode.extract(from: "[٢٤/١٢، ٨:٤٠ م] أم خالد: \(pageInvitation)\n[٢٤/١٢، ٨:٤١ م] أبو خالد: ما شاء الله"), "K7Q2MXAF")
    }

    func testThePagesLinkAlone() {
        XCTAssertEqual(InviteCode.extract(from: "\(page)#K7Q2MXAF"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.extract(from: "  \(page)#k7q2mxaf\n"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.extract(from: "\(page)#K7Q2MXAF?utm=x"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.read("\(page)#K7Q2MXAF9"), .unreadable)
        XCTAssertEqual(InviteCode.read("\(page)#K7Q2MX"), .unreadable)
        XCTAssertEqual(InviteCode.read("\(page)#"), .unreadable)
        XCTAssertEqual(InviteCode.read(page), .unreadable)
    }

    func testThePagesLinkMustAgreeToo() {
        XCTAssertEqual(InviteCode.read("الرمز: K7Q2MXAF\n\(page)#ABCDEFGH"), .unreadable)
        XCTAssertEqual(InviteCode.read("\(page)#K7Q2MXAF khatmatalbait://join/ABCDEFGH"), .unreadable)
        XCTAssertEqual(InviteCode.extract(from: "\(page)#K7Q2MXAF khatmatalbait://join/K7Q2MXAF"), "K7Q2MXAF")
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

    /// Typed letter by letter, or deleted again, the field is left to whoever is typing; whole or pasted, it's rewritten.
    func testTheFieldIsRewrittenOnlyOnceTheCodeIsWhole() {
        let shown = "K7Q2 MXAF"
        for n in 1..<shown.count {
            XCTAssertFalse(InviteCode.isSettled(InviteCode.extract(from: String(shown.prefix(n)))), "\(n) typed or left")
        }
        for whole in [shown, "k7q2mxaf", "الرمز: K7Q2MXAF — khatmatalbait://join/K7Q2MXAF", "", "أهلًا وسهلًا بكم"] {
            XCTAssertTrue(InviteCode.isSettled(InviteCode.extract(from: whole)), whole)
        }
        XCTAssertFalse(InviteCode.isSettled("K7Q2MXAF9"), "one too many stays in sight")
    }

    func testSentenceWithoutCodeIsFlagged() {
        XCTAssertTrue(InviteCode.isUnreadablePaste("دعوة للانضمام إلى بيتنا في «ختمة البيت»"))
        XCTAssertFalse(InviteCode.isUnreadablePaste("K7Q2"))   // still typing, not a paste
    }

    func testCircledNumberDoesNotCrash() {
        // «⑩» has the whole-number value 10.
        XCTAssertEqual(InviteCode.extract(from: "⑩ الرمز: K7Q2MXAF"), "K7Q2MXAF")
        XCTAssertEqual(InviteCode.extract(from: "½ ⑩ ٣"), "")
    }

    func testLabelAndLinkMustAgree() {
        // A forwarded message whose link belongs to another house.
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
