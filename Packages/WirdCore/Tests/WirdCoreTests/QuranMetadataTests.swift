import XCTest
@testable import WirdCore

/// The Madinah mushaf's structure (King Fahd Complex, Hafs, 604 pages), checked against its
/// printed index of suras and juz.
final class QuranMetadataTests: XCTestCase {
    let q = Quran.shared

    /// The page each juz begins on.
    static let juzStartPages = [1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 201, 222, 242, 262, 282,
                                302, 322, 342, 362, 382, 402, 422, 442, 462, 482, 502, 522, 542, 562, 582]
    /// The verse each juz begins with.
    static let juzStartVerses = [VerseRef(1, 1), VerseRef(2, 142), VerseRef(2, 253), VerseRef(3, 93), VerseRef(4, 24),
                                 VerseRef(4, 148), VerseRef(5, 82), VerseRef(6, 111), VerseRef(7, 88), VerseRef(8, 41),
                                 VerseRef(9, 93), VerseRef(11, 6), VerseRef(12, 53), VerseRef(15, 1), VerseRef(17, 1),
                                 VerseRef(18, 75), VerseRef(21, 1), VerseRef(23, 1), VerseRef(25, 21), VerseRef(27, 56),
                                 VerseRef(29, 46), VerseRef(33, 31), VerseRef(36, 28), VerseRef(39, 32), VerseRef(41, 47),
                                 VerseRef(46, 1), VerseRef(51, 31), VerseRef(58, 1), VerseRef(67, 1), VerseRef(78, 1)]
    /// The page each sura begins on, suras 1 to 114.
    static let suraStartPages = [
        1, 2, 50, 77, 106, 128, 151, 177, 187, 208, 221, 235, 249, 255, 262, 267, 282, 293, 305, 312,
        322, 332, 342, 350, 359, 367, 377, 385, 396, 404, 411, 415, 418, 428, 434, 440, 446, 453, 458, 467,
        477, 483, 489, 496, 499, 502, 507, 511, 515, 518, 520, 523, 526, 528, 531, 534, 537, 542, 545, 549,
        551, 553, 554, 556, 558, 560, 562, 564, 566, 568, 570, 572, 574, 575, 577, 578, 580, 582, 583, 585,
        586, 587, 587, 589, 590, 591, 591, 592, 593, 594, 595, 595, 596, 596, 597, 597, 598, 598, 599, 599,
        600, 600, 601, 601, 601, 602, 602, 602, 603, 603, 603, 604, 604, 604,
    ]

    func testCounts() {
        XCTAssertEqual(Quran.pageCount, 604)
        XCTAssertEqual(Quran.juzCount, 30)
        XCTAssertEqual(q.suras.count, 114)
        XCTAssertEqual(q.suras.reduce(0) { $0 + $1.ayas }, Quran.verseCount)
        XCTAssertEqual(Quran.verseCount, 6236)
        // Each sura's verses follow straight on from the one before.
        for s in 1..<114 { XCTAssertEqual(q.suras[s].start, q.suras[s - 1].start + q.suras[s - 1].ayas, "sura \(s + 1)") }
        XCTAssertEqual(q.suras.filter(\.isMeccan).count, 86)
        XCTAssertEqual(q.sura(1).ayas, 7)
        XCTAssertEqual(q.sura(2).ayas, 286)
        XCTAssertEqual(q.sura(108).ayas, 3)
        XCTAssertEqual(q.sura(114).ayas, 6)
        XCTAssertFalse(q.sura(2).isMeccan)
        XCTAssertTrue(q.sura(1).isMeccan)
    }

    /// A line never ends between a word and its pause mark, and nothing but that space changes.
    func testPauseMarksStayWithTheirWord() {
        var held = 0
        for i in 0..<Quran.verseCount {
            let text = q.displayParts(q.ref(at: i)).body, set = Quran.heldTogether(text)
            // Scalar by scalar: a space and the mark on it are one character to Swift.
            XCTAssertEqual(set.unicodeScalars.map { $0 == "\u{00A0}" ? " " : $0 }, Array(text.unicodeScalars))
            XCTAssertNil(set.range(of: " [\u{06D6}-\u{06DC}\u{06E9}]", options: .regularExpression), "verse \(i)")
            XCTAssertNil(set.range(of: "\u{06DE} ", options: .regularExpression), "verse \(i)")
            if set != text { held += 1 }
        }
        XCTAssertGreaterThan(held, 2000)
    }

    /// The pages, the suras and the parts each hold every verse once, in order; and what is shown is the text as
    /// it is in the file, the basmala only standing on its own line.
    func testEveryVerseIsShownOnceInOrderAndUnaltered() {
        let all = (0..<Quran.verseCount).map(q.ref(at:))
        XCTAssertEqual((1...Quran.pageCount).flatMap(q.verses(onPage:)), all)
        XCTAssertEqual((1...114).flatMap { s in (1...q.sura(s).ayas).map { VerseRef(s, $0) } }, all)
        XCTAssertEqual(all.map(q.index(of:)), Array(0..<Quran.verseCount))
        for juz in 1...30 {
            let refs = q.pages(inJuz: juz).flatMap(q.verses(onPage:)).filter { q.juz(of: $0) == juz }
            XCTAssertEqual(refs.count, q.verseCount(inJuz: juz), "juz \(juz)")
            XCTAssertEqual(refs, all.filter { q.juz(of: $0) == juz }, "juz \(juz)")
        }
        for ref in all {
            let shown = q.displayParts(ref)
            // Scalar by scalar: Swift calls two spellings of a letter equal.
            XCTAssertEqual(Array(((shown.basmala.map { $0 + " " } ?? "") + shown.body).unicodeScalars), Array(q.text(ref).unicodeScalars), "\(ref)")
            XCTAssertEqual(shown.basmala != nil, ref.aya == 1 && ref.sura != 1 && ref.sura != 9, "\(ref)")
            XCTAssertFalse(shown.body.isEmpty, "\(ref)")
        }
    }

    /// The file is read line after line and its own numbers were never looked at: a line lost and another repeated
    /// would have moved every verse after it without a word. Its whole content is held too: Tanzil's text is
    /// never edited, so this changes only with a new release of theirs.
    func testTheTextFileIsTanzilsLineByLine() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "quran-uthmani", withExtension: "txt"))
        let data = try Data(contentsOf: url)
        let lines = String(decoding: data, as: UTF8.self).split(separator: "\n").filter { !$0.hasPrefix("#") }
        XCTAssertEqual(lines.count, Quran.verseCount)
        for (i, line) in lines.enumerated() {
            let ref = q.ref(at: i)
            XCTAssertTrue(line.hasPrefix("\(ref.sura)|\(ref.aya)|"), "line \(i + 1) is \(line.prefix(8)), not \(ref)")
        }
        // FNV-1a, 64 bits: nothing to import for it.
        let print = data.withUnsafeBytes { bytes in
            var sum: UInt64 = 0xcbf29ce484222325
            for byte in bytes { sum = (sum ^ UInt64(byte)) &* 0x100000001b3 }
            return sum
        }
        XCTAssertEqual(print, 0x4530c298616797b3)
    }

    // MARK: The spot checks every mushaf reader knows

    func testPageOneIsAlFatihaInJuzOne() {
        XCTAssertEqual(q.verses(onPage: 1), (1...7).map { VerseRef(1, $0) })
        XCTAssertEqual(q.headerSura(ofPage: 1).name, "الفاتحة")
        XCTAssertEqual(q.juz(ofPage: 1), 1)
        XCTAssertEqual(q.surasStarting(onPage: 1), [1])
        XCTAssertEqual(q.firstVerse(onPage: 2), VerseRef(2, 1))
        XCTAssertEqual(q.verses(onPage: 2).last, VerseRef(2, 5))
    }

    func testPage22StartsJuzTwo() {
        XCTAssertEqual(q.firstVerse(onPage: 22), VerseRef(2, 142))
        XCTAssertEqual(q.juz(ofPage: 21), 1)
        XCTAssertEqual(q.juz(ofPage: 22), 2)
        XCTAssertEqual(q.headerSura(ofPage: 22).name, "البقرة")
        XCTAssertEqual(q.pages(inJuz: 1), 1...21)
    }

    func testPage582StartsJuzThirtyWithAnNaba() {
        XCTAssertEqual(q.firstVerse(onPage: 582), VerseRef(78, 1))
        XCTAssertEqual(q.juz(ofPage: 581), 29)
        XCTAssertEqual(q.juz(ofPage: 582), 30)
        XCTAssertEqual(q.surasStarting(onPage: 582), [78])
        XCTAssertEqual(q.headerSura(ofPage: 582).name, "النبأ")
        XCTAssertEqual(q.pages(inJuz: 30), 582...604)
    }

    func testPage604HoldsTheLastThreeSuras() {
        XCTAssertEqual(q.surasStarting(onPage: 604), [112, 113, 114])
        XCTAssertEqual(Set(q.verses(onPage: 604).map(\.sura)), [112, 113, 114])
        XCTAssertEqual(q.verses(onPage: 604).count, 4 + 5 + 6)
        XCTAssertEqual(q.sura(112).name, "الإخلاص")
        XCTAssertEqual(q.sura(113).name, "الفلق")
        XCTAssertEqual(q.sura(114).name, "الناس")
        XCTAssertEqual(q.juz(ofPage: 604), 30)
        XCTAssertEqual(q.verses(onPage: 604).last, VerseRef(114, 6))
    }

    func testFamousPages() {
        XCTAssertEqual(q.page(of: VerseRef(2, 255)), 42)    // Ayat al-Kursi
        XCTAssertEqual(q.page(of: VerseRef(2, 286)), 49)    // the end of al-Baqarah
        XCTAssertEqual(q.page(of: VerseRef(18, 1)), 293)    // al-Kahf
        XCTAssertEqual(q.page(of: VerseRef(36, 1)), 440)    // Ya-Sin
        XCTAssertEqual(q.page(of: VerseRef(67, 1)), 562)    // al-Mulk
        XCTAssertEqual(q.page(of: VerseRef(55, 1)), 531)    // ar-Rahman
    }

    // MARK: Whole indexes

    func testSuraIndex() {
        XCTAssertEqual(Self.suraStartPages.count, 114)
        for (i, page) in Self.suraStartPages.enumerated() {
            XCTAssertEqual(q.page(of: VerseRef(i + 1, 1)), page, "sura \(i + 1)")
            XCTAssertTrue(q.surasStarting(onPage: page).contains(i + 1), "sura \(i + 1)")
        }
        // A sura that doesn't start on a page is the header of the page it continues on.
        XCTAssertEqual(q.headerSura(ofPage: 49).name, "البقرة")
        XCTAssertEqual(q.headerSura(ofPage: 50).name, "آل عمران")
        XCTAssertTrue(q.surasStarting(onPage: 3).isEmpty)
    }

    func testJuzIndex() {
        for j in 1...30 {
            XCTAssertEqual(q.juz(of: Self.juzStartVerses[j - 1]), j, "juz \(j)")
            XCTAssertEqual(q.pages(inJuz: j).lowerBound, Self.juzStartPages[j - 1], "juz \(j)")
            XCTAssertEqual(q.page(of: Self.juzStartVerses[j - 1]), Self.juzStartPages[j - 1], "juz \(j)")
            // Hizb quarters line up with the juz: 8 quarters (4 per hizb) to each juz.
            XCTAssertEqual(q.quarter(of: Self.juzStartVerses[j - 1]), (j - 1) * 8 + 1, "juz \(j)")
            if j > 1 {
                XCTAssertEqual(q.juz(of: q.ref(at: q.index(of: Self.juzStartVerses[j - 1]) - 1)), j - 1, "end of juz \(j - 1)")
            }
        }
        // Most juz are 20 pages; the first has 21 and the last 23.
        XCTAssertEqual(q.pages(inJuz: 2).count, 20)
        XCTAssertEqual(q.pages(inJuz: 15).count, 20)
        XCTAssertEqual(q.pages(inJuz: 1).count, 21)
        XCTAssertEqual(q.pages(inJuz: 30).count, 23)
    }

    /// Four juz begin part-way down a page, so that page belongs to both neighbours; everywhere
    /// else a page is in exactly one juz. A page's own juz is that of its first verse.
    func testPagesSharedByTwoJuz() {
        var owners = [Int: [Int]]()
        for j in 1...30 { for p in q.pages(inJuz: j) { owners[p, default: []].append(j) } }
        XCTAssertEqual(owners.count, 604)
        XCTAssertEqual(Set(owners.filter { $0.value.count > 1 }.keys), [62, 121, 201, 502])
        XCTAssertTrue(owners.values.allSatisfy { $0.count <= 2 })
        XCTAssertEqual(q.juz(ofPage: 62), 3)    // opens with 3:92, the last verse of juz 3
        XCTAssertEqual(q.juz(ofPage: 63), 4)
        XCTAssertEqual(q.juz(ofPage: 502), 25)  // al-Jathiyah's end, then al-Ahqaf begins juz 26
        XCTAssertEqual(q.surasStarting(onPage: 502), [46])
    }

    func testPagesAndJuzOnlyMoveForward() {
        var lastJuz = 1, lastSura = 1
        var seenJuz = Set<Int>()
        for p in 1...604 {
            let juz = q.juz(ofPage: p), sura = q.firstVerse(onPage: p).sura
            XCTAssertTrue(juz == lastJuz || juz == lastJuz + 1, "page \(p)")
            XCTAssertGreaterThanOrEqual(sura, lastSura, "page \(p)")
            XCTAssertFalse(q.verses(onPage: p).isEmpty, "page \(p)")
            lastJuz = juz; lastSura = sura
            seenJuz.insert(juz)
        }
        XCTAssertEqual(seenJuz, Set(1...30))
    }

    func testSajdas() {
        let sajdas = (0..<Quran.verseCount).map(q.ref(at:)).filter(q.isSajda)
        XCTAssertEqual(sajdas.count, 15)
        XCTAssertEqual(sajdas.first, VerseRef(7, 206))
        XCTAssertEqual(sajdas.last, VerseRef(96, 19))
        XCTAssertTrue(sajdas.contains(VerseRef(53, 62)))
    }
}
