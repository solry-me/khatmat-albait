import Foundation

/// A house code, read out of whatever someone typed or pasted into «رمز البيت».
///
/// Families mostly receive the code inside the WhatsApp invitation (`Copy.Circle.inviteMessage`), so the field accepts
/// the bare code (any case, grouped with a space or hyphen, typed with Arabic-Indic digits), either of the app's links,
/// or the whole message. Anything ambiguous reads as no code at all, never as a guess.
public enum InviteCode {
    /// The server's alphabet (`new_circle_code` in supabase/schema.sql): no I, L, O, 0 or 1.
    public static let alphabet = Set("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
    public static let length = 8

    public enum Reading: Equatable {
        /// A complete code, or the part typed so far (letters and digits only).
        case code(String)
        /// A pasted message or link whose code can't be told for certain.
        case unreadable
    }

    public static func read(_ input: String) -> Reading {
        let text = westernDigits(input).uppercased()
        // The invitation names its code twice: after «الرمز» and in the link. Both must agree, so a forwarded message
        // with another house's link can't join that house.
        var found: [String?] = []
        // The link is khatmatalbait://join/K7Q2MXAF, or the page's …/join.html#K7Q2MXAF (docs/join.html).
        for start in ["JOIN/", "JOIN.HTML#"] {
            if let link = text.range(of: start) { found.append(code(in: text[link.upperBound...], grouped: false)) }
        }
        if let label = text.range(of: "الرمز") { found.append(code(in: text[label.upperBound...], grouped: true)) }
        if !found.isEmpty {
            let codes = Set(found.compactMap { $0 })
            guard !found.contains(nil), codes.count == 1, let only = codes.first else { return .unreadable }
            return .code(only)
        }
        // Typed (or a bare code): partial while typing, and never cut short. A ninth character
        // shows as such and keeps Join off, rather than silently joining a different code.
        let compact = text.filter { !$0.isWhitespace && $0 != "-" }
        if compact.allSatisfy(isLetterOrDigit) { return .code(String(compact.prefix(16))) }
        // Some other message: exactly one code-shaped word (or two groups of four) in it.
        let words = text.split(whereSeparator: { !isLetterOrDigit($0) }).map(String.init)
        var candidates = Set(words.filter(isValid))
        for (a, b) in zip(words, words.dropFirst()) where a.count == 4 && b.count == 4 && isValid(a + b) {
            candidates.insert(a + b)
        }
        return candidates.count == 1 ? .code(candidates.first!) : .unreadable
    }

    /// The code the field should hold: complete, partial while typing, or empty when unreadable.
    public static func extract(from input: String) -> String {
        if case let .code(code) = read(input) { return code }
        return ""
    }

    /// A complete code the server could have issued.
    public static func isValid(_ code: String) -> Bool {
        code.count == length && code.allSatisfy { alphabet.contains($0) }
    }

    /// Whether the field may be rewritten to show `code` as the app writes it: once it is whole, or when there is none.
    /// Never halfway: rewritten between two quick keys, the field lost the second.
    public static func isSettled(_ code: String) -> Bool { code.isEmpty || isValid(code) }

    /// A pasted message or link with no certain code: the join form says why Join stays off.
    public static func isUnreadablePaste(_ input: String) -> Bool { read(input) == .unreadable }

    /// The code just after a link's `join/` or the label «الرمز»: exactly eight letters and digits.
    /// After the label, a colon or spaces may come first, and one space or hyphen may split the
    /// code in two groups of four (`K7Q2 MXAF`), as the app itself shows it.
    private static func code(in tail: Substring, grouped: Bool) -> String? {
        var i = tail.startIndex
        if grouped {
            while i < tail.endIndex, tail[i].isWhitespace || tail[i] == ":" || tail[i] == "：" { i = tail.index(after: i) }
        }
        var code = ""
        while i < tail.endIndex {
            let c = tail[i]
            if isLetterOrDigit(c) {
                code.append(c)
                if code.count > length { return nil }      // longer than any code: not a guess
            } else if grouped, code.count == 4, c == " " || c == "-",
                      tail.index(after: i) < tail.endIndex, isLetterOrDigit(tail[tail.index(after: i)]) {
                // the space or hyphen between the two groups
            } else {
                break
            }
            i = tail.index(after: i)
        }
        return isValid(code) ? code : nil
    }

    private static func isLetterOrDigit(_ c: Character) -> Bool { c.isASCII && (c.isLetter || c.isNumber) }

    /// Arabic-Indic (and other decimal) digits become 0–9. Only single decimal digits convert: «⑩» has the value 10,
    /// and building one Character from "10" crashed the paste.
    private static func westernDigits(_ s: String) -> String {
        String(s.map { c -> Character in
            guard !c.isASCII, c.unicodeScalars.count == 1, let scalar = c.unicodeScalars.first,
                  scalar.properties.numericType == .decimal,
                  let value = c.wholeNumberValue, (0...9).contains(value) else { return c }
            return Character(String(value))
        })
    }
}
