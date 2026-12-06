import Foundation

/// Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩), used everywhere in the UI.
public enum ArabicNumerals {
    private static let digits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    public static func string(_ n: Int) -> String {
        String(String(n).map { c in c.wholeNumberValue.map { digits[$0] } ?? c })
    }

    /// Converts any Western digits inside a string.
    public static func convert(_ s: String) -> String {
        String(s.map { c in c.isASCII ? (c.wholeNumberValue.map { digits[$0] } ?? c) : c })
    }
}

public extension Int {
    /// `12.ar` -> "١٢"
    var ar: String { ArabicNumerals.string(self) }
}
