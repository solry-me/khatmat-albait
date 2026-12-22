import XCTest
@testable import WirdCore

final class QuranSearchTests: XCTestCase {
    func testNamesHoweverTheyAreTyped() {
        for query in ["البقرة", "البقره", "بقرة", "سورة البقرة", "  البَقَرَة "] {
            XCTAssertEqual(QuranSearch.hits(query), [.sura(2)], query)
        }
        XCTAssertEqual(QuranSearch.hits("الاسراء"), [.sura(17)])
        XCTAssertEqual(QuranSearch.hits("الإسراء"), [.sura(17)])
        XCTAssertEqual(QuranSearch.hits("آل عمران"), [.sura(3)])
        XCTAssertEqual(QuranSearch.hits("ال عمران"), [.sura(3)])
        XCTAssertEqual(QuranSearch.hits("المؤمنون"), [.sura(23)])
        XCTAssertTrue(QuranSearch.hits("الملك").contains(.sura(67)))
    }

    func testEverySuraIsFoundByItsOwnName() {
        for s in 1...114 {
            XCTAssertTrue(QuranSearch.hits(Quran.shared.sura(s).name).contains(.sura(s)), Quran.shared.sura(s).name)
        }
    }

    func testNamesThatBeginWithTheWordsComeFirst() {
        XCTAssertEqual(QuranSearch.hits("ص").first, .sura(38))
        XCTAssertEqual(QuranSearch.hits("ق").first, .sura(50))
    }

    func testNumbersInEitherDigits() {
        XCTAssertEqual(QuranSearch.hits("٢٩٣"), [.page(293)])
        XCTAssertEqual(QuranSearch.hits("293"), [.page(293)])
        XCTAssertEqual(QuranSearch.hits("صفحة ٢٩٣"), [.page(293)])
        XCTAssertEqual(QuranSearch.hits("30"), [.page(30), .juz(30), .sura(30)])
        XCTAssertEqual(QuranSearch.hits("الجزء ٣٠"), [.page(30), .juz(30), .sura(30)])
        XCTAssertEqual(QuranSearch.hits("0"), [])
        XCTAssertEqual(QuranSearch.hits("605"), [])
    }

    func testOnlyWithinAFamilyPart() {
        XCTAssertEqual(QuranSearch.hits("البقرة", suras: 67...77, pages: 562...581), [])
        XCTAssertEqual(QuranSearch.hits("٥٧٠", suras: 67...77, pages: 562...581), [.page(570)])
        XCTAssertEqual(QuranSearch.hits("70", suras: 67...77, pages: 562...581), [.sura(70)])
    }

    func testNothing() {
        XCTAssertEqual(QuranSearch.hits(""), [])
        XCTAssertEqual(QuranSearch.hits("   "), [])
        XCTAssertEqual(QuranSearch.hits("xyz"), [])
    }
}
