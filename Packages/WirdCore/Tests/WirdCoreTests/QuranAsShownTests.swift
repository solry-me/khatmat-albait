import Foundation
import XCTest
@testable import WirdCore

/// What reaches the screen, VoiceOver and the pasteboard, held against the file itself, scalar by scalar over all
/// 6,236 verses. The file is read here by its bytes, not by `Quran`, so a fault in the reading can't hide itself.
///
/// The app's screens can't be built without a Mac. How they join these pieces (`QuranVersesText.attributed`,
/// `Copy.Reader.quote`, `Copy.Reader.spokenVerse`) is repeated here, and `scripts/check_quran.py` fails when
/// those lines of the app are no longer the ones repeated.
final class QuranAsShownTests: XCTestCase {
    private typealias Scalars = [Unicode.Scalar]
    private let q = Quran.shared
    private static let space: Unicode.Scalar = " ", noBreak: Unicode.Scalar = "\u{00A0}"
    private static let verseSign: Unicode.Scalar = "\u{06DD}", quarterSign: Unicode.Scalar = "\u{06DE}", sajdaSign: Unicode.Scalar = "\u{06E9}"

    /// The verses as the file holds them.
    private func file() throws -> [(ref: VerseRef, words: Scalars)] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "quran-uthmani", withExtension: "txt"))
        return try Data(contentsOf: url).split(separator: 0x0A).filter { $0.first != 0x23 }.map { line in
            let parts = line.split(separator: 0x7C, maxSplits: 2, omittingEmptySubsequences: false)
            XCTAssertEqual(parts.count, 3)
            func text(_ i: Int) -> String { String(decoding: parts[i], as: UTF8.self) }
            return (VerseRef(try XCTUnwrap(Int(text(0))), try XCTUnwrap(Int(text(1)))), Array(text(2).unicodeScalars))
        }
    }

    /// The file's verse without the basmala before it: after the fourth space in a sura's first verse, but for
    /// al-Fatiha, whose first verse it is, and at-Tawba, which has none.
    private func parts(_ ref: VerseRef, _ words: Scalars) -> (basmala: Scalars?, body: Scalars) {
        guard ref.aya == 1, ref.sura != 1, ref.sura != 9 else { return (nil, words) }
        let fourth = words.indices.filter { words[$0] == Self.space }[3]
        return (Array(words[..<fourth]), Array(words[(fourth + 1)...]))
    }

    func testAPageShowsEveryCharacterOfTheFileInItsOrder() throws {
        let verses = try file()
        XCTAssertEqual(verses.count, 6236)
        var words: [VerseRef: Scalars] = [:]
        for verse in verses { words[verse.ref] = verse.words }

        var shownVerses = 0, basmalas = 0, noBreaks = 0
        for page in 1...Quran.pageCount {
            let refs = q.verses(onPage: page)
            var shown = Scalars(), wanted = Scalars()
            for (i, ref) in refs.enumerated() {
                let split = parts(ref, try XCTUnwrap(words[ref])), display = q.displayParts(ref)
                XCTAssertEqual(display.basmala.map { Array($0.unicodeScalars) }, split.basmala, "\(ref)")
                if split.basmala != nil { basmalas += 1 }
                // As `QuranVersesText.attributed` joins them.
                let held = Quran.heldTogether(display.body)
                shown += Array((held + "\u{00A0}").unicodeScalars) + Array(("\u{06DD}" + ref.aya.ar).unicodeScalars)
                if i < refs.count - 1 { shown.append(Self.space) }
                noBreaks += held.unicodeScalars.filter { $0 == Self.noBreak }.count

                wanted += split.body + [Self.space, Self.verseSign] + Array(ref.aya.ar.unicodeScalars)
                if i < refs.count - 1 { wanted.append(Self.space) }
                shownVerses += 1
            }
            // Only the kind of space may differ.
            XCTAssertEqual(shown.map { $0 == Self.noBreak ? Self.space : $0 }, wanted, "page \(page)")
        }
        XCTAssertEqual(shownVerses, 6236)
        XCTAssertEqual(basmalas, 112)
        XCTAssertGreaterThan(noBreaks, 4000)
        // The file has neither of the two characters the screen adds.
        XCTAssertFalse(verses.contains { $0.words.contains(Self.noBreak) || $0.words.contains(Self.verseSign) })
    }

    func testAVerseIsCopiedAndSpokenAsTheFileHasIt() throws {
        for (ref, words) in try file() {
            let body = q.displayParts(ref).body, name = q.sura(ref.sura).name
            // As `Copy.Reader.quote` and `Copy.Reader.spokenVerse` write them.
            let quote = "﴿\(body)﴾ [\(name): \(ref.aya.ar)]", spoken = "الآية \(ref.aya.ar)، \(body)"
            let wanted = parts(ref, words).body
            XCTAssertEqual(Array(quote.unicodeScalars), ["﴿"] + wanted + Array("﴾ [\(name): \(ref.aya.ar)]".unicodeScalars), "\(ref)")
            XCTAssertEqual(Array(spoken.unicodeScalars.suffix(wanted.count)), wanted, "\(ref)")
        }
    }

    /// The two suras whose first verse is shown whole.
    func testAlFatihaAndAtTawbaOpenWithTheirOwnFirstVerse() throws {
        for (ref, words) in try file() where ref == VerseRef(1, 1) || ref == VerseRef(9, 1) {
            XCTAssertNil(q.displayParts(ref).basmala, "\(ref)")
            XCTAssertEqual(Array(q.displayParts(ref).body.unicodeScalars), words, "\(ref)")
            // Four words are the basmala's own; at-Tawba's first verse has none before it.
            XCTAssertEqual(words == Array(q.basmala.unicodeScalars), ref.sura == 1)
        }
    }

    /// The signs inside the text and the lists beside it say the same.
    func testTheSignsInTheTextAgreeWithTheLists() throws {
        let verses = try file()
        XCTAssertEqual(verses.filter { $0.words.contains(Self.sajdaSign) }.map(\.ref),
                       verses.map(\.ref).filter(q.isSajda))
        // ۞ stands where a quarter opens, except at a sura's first verse, where the mushaf leaves it out.
        let signs = Set(verses.filter { $0.words.contains(Self.quarterSign) }.map(\.ref))
        let opens = Set(verses.map(\.ref).filter { ref in
            let i = q.index(of: ref)
            return i == 0 || q.quarter(of: ref) != q.quarter(of: q.ref(at: i - 1))
        })
        XCTAssertEqual(opens.count, 240)
        // Tanzil's list opens quarter 106 at 15:50, while its own text, the King Fahd Complex's and quran.com
        // open it at 15:49 (found 25 Dec 2026). No screen shows a quarter. Once the list is put right, both are empty.
        XCTAssertEqual(signs.subtracting(opens), [VerseRef(15, 49)])
        XCTAssertEqual(opens.subtracting(signs).filter { $0.aya != 1 }, [VerseRef(15, 50)])
    }

    /// The search folds letters to find a sura's name. It finds each by the name shown, and never touches the text.
    func testTheSearchFindsEverySuraByItsName() {
        for s in 1...114 { XCTAssertEqual(QuranSearch.hits(q.sura(s).name).first, .sura(s), "sura \(s)") }
    }
}
