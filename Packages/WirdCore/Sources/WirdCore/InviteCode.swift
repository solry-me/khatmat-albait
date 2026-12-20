import Foundation

/// A house code, read out of whatever someone typed or pasted into «رمز البيت».
///
/// Families mostly receive the code inside the WhatsApp invitation
/// (`Copy.Circle.inviteMessage`), so the field accepts the bare code (any case, grouped with a
/// space or hyphen, typed with Arabic-Indic digits), the app's join link, or the whole message.
public enum InviteCode {
    /// The server's alphabet (`new_circle_code` in supabase/schema.sql): no I, L, O, 0 or 1.
    public static let alphabet = Set("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
    public static let length = 8

    /// Up to eight code characters from `input`. Inside a link or the invitation it reads the code
    /// after `join/` (or after «الرمز»), so the message's opening words never become a code.
    public static func extract(from input: String) -> String {
        let text = westernDigits(input).uppercased()
        var tail = Substring(text)
        if let link = text.range(of: "JOIN/") {
            tail = text[link.upperBound...]
        } else if let label = text.range(of: "الرمز") {
            tail = text[label.upperBound...]
        }
        return String(tail.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(length))
    }

    /// A complete code the server could have issued.
    public static func isValid(_ code: String) -> Bool {
        code.count == length && code.allSatisfy { alphabet.contains($0) }
    }

    /// True when `input` holds Arabic text (a pasted sentence) but no complete code, so the
    /// join form can say why its button stays off.
    public static func isUnreadablePaste(_ input: String) -> Bool {
        let hasArabicWords = input.unicodeScalars.contains { (0x0621...0x064A).contains($0.value) }
        return hasArabicWords && !isValid(extract(from: input))
    }

    private static func westernDigits(_ s: String) -> String {
        String(s.map { c -> Character in
            guard !c.isASCII, let value = c.wholeNumberValue else { return c }
            return Character(String(value))
        })
    }
}
