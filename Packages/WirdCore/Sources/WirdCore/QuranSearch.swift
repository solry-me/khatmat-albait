import Foundation

/// The index's search: a sura by name or number, a juz or a page by number. Names only; the Quran's
/// own text is never searched or altered here.
public enum QuranSearch {
    public enum Hit: Hashable, Sendable {
        case sura(Int)
        case juz(Int)
        case page(Int)
    }

    /// What `query` means within the suras and pages this reading covers (the whole mushaf, or a
    /// family part). A number offers that page, juz and sura, the page first (a mushaf's most
    /// quoted number); words match sura names however the hamza, the tāʾ or the diacritics are
    /// typed. An empty query has no hits: the caller shows its whole list.
    public static func hits(_ query: String, in quran: Quran = .shared,
                            suras: ClosedRange<Int> = 1...114, pages: ClosedRange<Int> = 1...Quran.pageCount) -> [Hit] {
        let text = plain(query)
        guard !text.isEmpty else { return [] }
        if let n = number(in: text) {
            var hits: [Hit] = []
            if pages.contains(n) { hits.append(.page(n)) }
            // A family part is one juz: there is no other to go to.
            if pages == 1...Quran.pageCount, (1...Quran.juzCount).contains(n) { hits.append(.juz(n)) }
            if suras.contains(n) { hits.append(.sura(n)) }
            return hits
        }
        let wanted = name(text)
        guard !wanted.isEmpty else { return [] }
        // The very name first («ص» is Sad, not as-Saffat), then names that begin with the words,
        // then names that hold them; each group in the mushaf's order.
        var exact: [Int] = [], begins: [Int] = [], holds: [Int] = []
        for s in suras {
            let candidate = name(plain(quran.sura(s).name))
            if candidate == wanted { exact.append(s) }
            else if candidate.hasPrefix(wanted) { begins.append(s) }
            else if candidate.contains(wanted) { holds.append(s) }
        }
        return (exact + begins + holds).map(Hit.sura)
    }

    /// Letters as people type them: no diacritics or tatweel, one alef, one yāʾ, hāʾ for tāʾ
    /// marbūṭa, no hamza seats, Western digits, single spaces. (The list of cities is searched by it too.)
    public static func plain(_ s: String) -> String {
        var out = ""
        for u in s.unicodeScalars {
            switch u.value {
            case 0x064B...0x065F, 0x0670, 0x0640, 0x200E, 0x200F: continue
            case 0x0622, 0x0623, 0x0625, 0x0671: out.append("ا")
            case 0x0649, 0x0626: out.append("ي")
            case 0x0624: out.append("و")
            case 0x0629: out.append("ه")
            case 0x0621: continue
            case 0x0660...0x0669: out.append(Character(Unicode.Scalar(u.value - 0x0660 + 48)!))
            case 0x06F0...0x06F9: out.append(Character(Unicode.Scalar(u.value - 0x06F0 + 48)!))
            default: out.unicodeScalars.append(u)
            }
        }
        return out.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The number in «٢٩٣», «صفحه 293» or «الجزء ٣»; nil for words, or for more than one number.
    private static func number(in text: String) -> Int? {
        let words = text.split(separator: " ").filter { !["صفحه", "الصفحه", "ص", "جزء", "الجز", "الجزء", "جز", "سوره", "رقم"].contains(String($0)) }
        guard words.count == 1, let n = Int(words[0]), n > 0 else { return nil }
        return n
    }

    /// The name without «سورة» or its article, so «بقره» and «سورة البقرة» find the same sura.
    private static func name(_ plain: String) -> String {
        var words = plain.split(separator: " ").map(String.init)
        if words.count > 1, words[0] == "سوره" { words.removeFirst() }
        return words.map { $0.hasPrefix("ال") && $0.count > 3 ? String($0.dropFirst(2)) : $0 }.joined(separator: " ")
    }
}
