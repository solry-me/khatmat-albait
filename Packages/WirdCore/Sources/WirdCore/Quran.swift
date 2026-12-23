import Foundation

/// A verse reference, e.g. 2:255.
public struct VerseRef: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let sura: Int
    public let aya: Int
    public init(_ sura: Int, _ aya: Int) { self.sura = sura; self.aya = aya }
    public static func < (a: VerseRef, b: VerseRef) -> Bool { (a.sura, a.aya) < (b.sura, b.aya) }
    public var description: String { "\(sura):\(aya)" }
}

public struct SuraInfo: Codable, Sendable, Hashable {
    public let name: String   // Arabic name, e.g. "البقرة"
    public let ayas: Int
    public let start: Int     // absolute index of its first verse (0-based)
    public let type: String   // "Meccan" or "Medinan"
    public let tname: String  // transliterated name
    public var isMeccan: Bool { type == "Meccan" }
}

private struct QuranMetaFile: Decodable {
    let suras: [SuraInfo]
    let pages: [[Int]]
    let juzs: [[Int]]
    let quarters: [[Int]]
    let sajdas: [[Int]]
}

/// The Quran text and the Madinah mushaf structure (604 pages, 30 juz, 240 quarters).
///
/// The text is Tanzil's Uthmani text (CC BY 3.0) and is **never modified**. The only
/// presentation step is `displayParts`, which shows the basmala that Tanzil puts at the
/// start of each sura's first verse as a separate header line. No character is changed.
public final class Quran: @unchecked Sendable {
    public static let shared = Quran()

    public static let pageCount = 604
    public static let verseCount = 6236
    public static let juzCount = 30

    public let suras: [SuraInfo]
    /// The basmala exactly as it appears as verse 1:1.
    public let basmala: String

    private let verses: [String]
    /// Where each sura begins, kept: `ref(at:)` runs for every verse on a page and rebuilt it.
    private let suraStarts: [Int]
    private let pageStarts: [Int]
    private let juzStarts: [Int]
    private let quarterStarts: [Int]
    private let sajdaIndices: Set<Int>

    public init(bundle: Bundle? = nil) {
        let bundle = bundle ?? .module
        guard
            let textURL = bundle.url(forResource: "quran-uthmani", withExtension: "txt"),
            let metaURL = bundle.url(forResource: "quran-meta", withExtension: "json"),
            let raw = try? String(contentsOf: textURL, encoding: .utf8),
            let metaData = try? Data(contentsOf: metaURL),
            let meta = try? JSONDecoder().decode(QuranMetaFile.self, from: metaData)
        else { fatalError("WirdCore: Quran resources missing from bundle") }

        var verses: [String] = []
        verses.reserveCapacity(Quran.verseCount)
        for line in raw.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("#") { continue }
            let parts = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3 else { continue }
            var text = String(parts[2])
            if text.hasSuffix("\r") { text.removeLast() }
            verses.append(text)
        }
        precondition(verses.count == Quran.verseCount, "WirdCore: expected 6236 verses, got \(verses.count)")

        self.suras = meta.suras
        self.verses = verses
        self.suraStarts = meta.suras.map(\.start)
        self.basmala = verses[0]
        func index(_ pair: [Int]) -> Int { meta.suras[pair[0] - 1].start + pair[1] - 1 }
        self.pageStarts = meta.pages.map(index)
        self.juzStarts = meta.juzs.map(index)
        self.quarterStarts = meta.quarters.map(index)
        self.sajdaIndices = Set(meta.sajdas.map(index))
    }

    // MARK: Indexing

    public func index(of ref: VerseRef) -> Int { suras[ref.sura - 1].start + ref.aya - 1 }

    public func ref(at index: Int) -> VerseRef {
        let s = Quran.lastIndex(in: suraStarts, notAfter: index)
        return VerseRef(s + 1, index - suras[s].start + 1)
    }

    public func text(_ ref: VerseRef) -> String { verses[index(of: ref)] }

    public func sura(_ number: Int) -> SuraInfo { suras[number - 1] }

    // MARK: Pages

    public func page(of ref: VerseRef) -> Int { Quran.lastIndex(in: pageStarts, notAfter: index(of: ref)) + 1 }

    public func verses(onPage page: Int) -> [VerseRef] {
        precondition((1...Quran.pageCount).contains(page))
        let start = pageStarts[page - 1]
        let end = page == Quran.pageCount ? Quran.verseCount : pageStarts[page]
        return (start..<end).map(ref(at:))
    }

    public func firstVerse(onPage page: Int) -> VerseRef { ref(at: pageStarts[page - 1]) }

    /// The juz a page belongs to (the juz of its first verse).
    public func juz(ofPage page: Int) -> Int { juz(of: firstVerse(onPage: page)) }

    public func juz(of ref: VerseRef) -> Int { Quran.lastIndex(in: juzStarts, notAfter: index(of: ref)) + 1 }

    /// The verse a juz opens with. Four juz begin mid-page (4 at 3:93, 7 at 5:82, 11 at 9:93,
    /// 26 at 46:1), so this isn't always the first verse of `pages(inJuz:)`'s first page.
    public func firstVerse(ofJuz juz: Int) -> VerseRef {
        precondition((1...Quran.juzCount).contains(juz))
        return ref(at: juzStarts[juz - 1])
    }

    /// The pages that make up a juz in the Madinah mushaf.
    public func pages(inJuz juz: Int) -> ClosedRange<Int> {
        precondition((1...Quran.juzCount).contains(juz))
        let first = page(of: ref(at: juzStarts[juz - 1]))
        guard juz < Quran.juzCount else { return first...Quran.pageCount }
        let next = juzStarts[juz]
        let nextPage = page(of: ref(at: next))
        let last = pageStarts[nextPage - 1] == next ? nextPage - 1 : nextPage
        return first...max(first, last)
    }

    /// How many verses a juz holds, from the verse it opens with to the next one's.
    public func verseCount(inJuz juz: Int) -> Int {
        precondition((1...Quran.juzCount).contains(juz))
        return (juz < Quran.juzCount ? juzStarts[juz] : Quran.verseCount) - juzStarts[juz - 1]
    }

    /// The suras with a verse in a juz.
    public func suras(inJuz juz: Int) -> ClosedRange<Int> {
        let first = firstVerse(ofJuz: juz).sura
        let end = juz < Quran.juzCount ? juzStarts[juz] : Quran.verseCount
        return first...ref(at: end - 1).sura
    }

    /// The suras whose first verse is on this page, in order.
    public func surasStarting(onPage page: Int) -> [Int] {
        verses(onPage: page).filter { $0.aya == 1 }.map(\.sura)
    }

    /// The sura shown in a page header: the sura of the first verse on the page.
    public func headerSura(ofPage page: Int) -> SuraInfo { sura(firstVerse(onPage: page).sura) }

    /// Hizb quarter (1...240) of a verse; hizb = (quarter + 3) / 4.
    public func quarter(of ref: VerseRef) -> Int { Quran.lastIndex(in: quarterStarts, notAfter: index(of: ref)) + 1 }

    public func isSajda(_ ref: VerseRef) -> Bool { sajdaIndices.contains(index(of: ref)) }

    // MARK: Display

    /// Splits the basmala Tanzil prefixes to verse 1 of every sura except 1 and 9,
    /// so the reader can show it as a header. Characters are never changed: the basmala is
    /// the first four words exactly as written in that verse (suras 95 and 97 spell it
    /// with a shadda, «بِّسْمِ», and that spelling is kept).
    public func displayParts(_ ref: VerseRef) -> (basmala: String?, body: String) {
        let text = self.text(ref)
        guard ref.aya == 1, ref.sura != 1, ref.sura != 9 else { return (nil, text) }
        var spaces = 0
        for i in text.indices where text[i] == " " {
            spaces += 1
            if spaces == 4 {
                return (String(text[..<i]), String(text[text.index(after: i)...]))
            }
        }
        return (nil, text)
    }

    /// The same words for setting in lines: a pause mark stays with the word before it, and the ۞ of a quarter
    /// with the word after. Tanzil writes a space there, so a line could end between them and leave the mark
    /// alone at the start of the next. Only the kind of space differs, and only on screen: what is copied or
    /// sent is the text itself.
    public static func heldTogether(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        var quarter = false
        let scalars = text.unicodeScalars
        for i in scalars.indices {
            let s = scalars[i]
            guard s == " " else { quarter = s == "\u{06DE}"; out.append(s); continue }
            let next = scalars.index(after: i)
            let mark = next < scalars.endIndex && (("\u{06D6}"..."\u{06DC}").contains(scalars[next]) || scalars[next] == "\u{06E9}")
            out.append(mark || quarter ? "\u{00A0}" : s)
            quarter = false
        }
        return String(out)
    }

    // MARK: Helpers

    /// Index of the last element <= value in a sorted array (binary search).
    static func lastIndex(in sorted: [Int], notAfter value: Int) -> Int {
        var lo = 0, hi = sorted.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if sorted[mid] <= value { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }
}
