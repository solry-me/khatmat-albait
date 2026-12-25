#if LOCK      // App/Lock/AppLock.swift
import Foundation

/// Arabic text the extensions show (they can't see the app's Copy). The owner proofreads this with
/// the rest of the copy.
enum LockText {
    static let appName = "ختمة البيت"

    static func digits(_ n: Int) -> String {
        let arabic: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
        return String(String(n).map { c in c.wholeNumberValue.map { arabic[$0] } ?? c })
    }

    static func pages(_ n: Int) -> String {
        // Extensions cannot import the app's Copy; mirror Copy.Common.counted's rules here.
        if n == 1 { return "صفحة واحدة" }
        if n == 2 { return "صفحتان" }
        let noun = (3...10).contains(n % 100) ? "صفحات" : "صفحة"
        return "\(digits(n)) \(noun)"
    }

    /// The lock screen over a shielded app.
    static func shieldTitle(_ pagesLeft: Int) -> String {
        pagesLeft > 0 ? "المتبقّي من قراءة اليوم: \(pages(pagesLeft))" : "قراءة اليوم أولًا"
    }
    static let shieldBody = "هذا اختيارك، وتُفتح تطبيقاتك بعد إتمام قراءة اليوم."
    static let openReader = "فتح المصحف"
    static func emergency(_ left: Int) -> String { "فتح مؤقت لمدة ٥ دقائق (المتبقّي اليوم: \(digits(left)))" }

    /// The lock screen during a prayer pause.
    static let pauseTitle = "وقت الصلاة"
    /// `thenReading`: the reading's own lock, which not everyone has on, goes on after it.
    static func pauseBody(_ until: Date, thenReading: Bool) -> String {
        "تنتهي وقفة الصلاة عند \(clock(until))" + (thenReading ? "، ويبقى قفل القراءة إن لم تكتمل قراءة اليوم." : ".")
    }
    private static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: date)
    }

    /// The lock screen at a prayer's time: which one, and what opens the apps.
    static func prayerTitle(_ slot: String) -> String {
        // As Copy.Prayer.name has them.
        let names = ["fajr": "الفجر", "dhuhr": "الظهر", "asr": "العصر", "maghrib": "المغرب", "isha": "العشاء"]
        return names[slot].map { "وقت صلاة \($0)" } ?? pauseTitle
    }
    static func prayerBody(_ until: Date) -> String {
        "ينتهي قفل الصلاة بتسجيلها في «\(appName)»، أو عند \(clock(until))."
    }

    /// Nothing holds the app any more and iOS hasn't lifted the screen yet: its button does.
    static let overTitle = "انتهى وقت القفل"
    static let overButton = "فتح"
    static let pauseClose = "إغلاق"

    /// The notification the lock screen sends (extensions can't open the app themselves).
    static let openReaderNote = "المصحف بانتظارك حيث توقّفت."
}
#endif
