import Foundation
import WirdCore

extension Date {
    /// "5:12" in the given time zone.
    func clock(_ tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = tz
        f.dateFormat = "h:mm"
        return f.string(from: self)
    }
}

enum ArabicDate {
    static func weekdayAndHijri(_ hijri: HijriDate, gregorian: Date, tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.timeZone = tz
        f.dateFormat = "EEEE"
        return "\(f.string(from: gregorian)) \(hijri.day.ar) \(monthName(hijri.month, genitive: true))"
    }

    static func gregorian(_ date: Date, tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        // Named, not left to the phone: set to Saudi Arabia it counts in Umm al-Qura's years.
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = tz
        f.dateFormat = "d MMMM y"
        return ArabicNumerals.convert(f.string(from: date))
    }

    /// `genitive` after a preposition: «حتى ١ ذي القعدة», not «ذو» (r37 check).
    static func monthName(_ m: Int, genitive: Bool = false) -> String {
        let name = ["محرّم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة",
                    "رجب", "شعبان", "رمضان", "شوّال", "ذو القعدة", "ذو الحجّة"][max(0, min(11, m - 1))]
        return genitive && name.hasPrefix("ذو ") ? "ذي" + name.dropFirst(2) : name
    }

    /// Full Arabic units; the prayer strip's section header can wrap this text.
    static func countdown(from now: Date, to date: Date) -> String {
        let minutes = max(0, Int(date.timeIntervalSince(now) / 60))
        let h = minutes / 60, m = minutes % 60
        return Copy.Common.countdown(hours: h, minutes: m)
    }

    /// Greeting by time of day.
    static func greeting(_ date: Date, tz: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let h = cal.component(.hour, from: date)
        return h < 12 ? "صباح الخير" : "مساء الخير"
    }
}

extension String {
    var arabicDigits: String { ArabicNumerals.convert(self) }
}
