import Foundation

/// Keeps plainly offensive words out of what a house's people read of each other: a member's name, the house's name and
/// its dedication (App Review 1.2). Whole words only, and only those that mean nothing else, so an ordinary name is
/// never refused; whatever gets through can be reported from the house's settings.
public enum NameFilter {
    /// Insults of several words, each of them ordinary: how many words the longest has.
    private static let longest = 3

    /// `limit`: how much of the text a house keeps (`clipped(toScalars:)`). Nobody reads what is cut off, and a good word cut
    /// in the middle can be left a bad one.
    public static func refuses(_ text: String, cutTo limit: Int = .max) -> Bool {
        refuses(text.clipped(toScalars: limit), hashes: RefusedWords.hashes)
    }

    static func refuses(_ text: String, hashes: Set<UInt64>) -> Bool {
        let words = words(in: text)
        return words.indices.contains { first in
            (first..<min(first + longest, words.count)).contains { last in
                hashes.contains(hash(words[first...last].joined(separator: " ")))
            }
        }
    }

    /// The words as they are compared, however they were typed: no diacritics, accents, tatweel or unseen characters, one
    /// form of each letter and digit, small letters.
    static func words(in text: String) -> [String] {
        var bare = String.UnicodeScalarView()
        for u in text.decomposedStringWithCompatibilityMapping.unicodeScalars {
            switch u.properties.generalCategory {
            // A skin colour is a modifier symbol; the Hangul filler is a letter nobody sees.
            case .nonspacingMark, .enclosingMark, .format, .modifierSymbol: continue
            case _ where u == "\u{3164}" || u == "\u{1160}": continue
            // Persian and Urdu keyboards have a kāf, a yāʾ and a hāʾ of their own.
            case _ where u == "\u{06A9}": bare.append("\u{0643}")
            case _ where u == "\u{06CC}": bare.append("\u{064A}")
            case _ where u == "\u{06C1}" || u == "\u{06BE}": bare.append("\u{0647}")
            default: bare.append(u)
            }
        }
        return QuranSearch.plain(String(bare)).lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// FNV-1a, salted. It keeps the words out of sight, not secret: whoever guesses one can check it, as with any hash.
    static func hash(_ words: String) -> UInt64 {
        (RefusedWords.salt + words).utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }
}

extension String {
    /// A name as it was typed, without the spaces round it; empty when there is nothing in it to see, or whoever chose it
    /// stood in the family with no name at all.
    public var asName: String {
        let seen = unicodeScalars.contains { u in
            switch u.properties.generalCategory {
            case .spaceSeparator, .lineSeparator, .paragraphSeparator, .control, .format, .nonspacingMark, .enclosingMark, .unassigned: false
            // Letters and a symbol that are drawn as nothing: the Hangul fillers and the empty Braille cell.
            default: !["\u{115F}", "\u{1160}", "\u{3164}", "\u{FFA0}", "\u{2800}"].contains(u)
            }
        }
        return seen ? trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }
}
