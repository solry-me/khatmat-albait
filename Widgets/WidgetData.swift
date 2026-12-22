import Foundation
import WirdCore

extension WidgetSnapshot {
    /// The date over the prayers: «الجمعة ١٢ رمضان», the civil day in the prayer city.
    func dateLine(at date: Date) -> String {
        let tz = location.timeZone
        let day = DayKey(date, timeZone: tz)
        let hijri = HijriCalendar(adjustment: hijriAdjustment, timeZone: tz, ramadanLength: ramadanLength)
        return ArabicDate.weekdayAndHijri(hijri.date(for: day), gregorian: day.startDate(in: tz), tz: tz)
    }

    /// For the widget gallery, before there is any reading of your own.
    static var sample: WidgetSnapshot {
        let day = DayKey(.now, timeZone: PrayerLocation.makkah.timeZone)
        return WidgetSnapshot(day: day, target: 20, pagesRead: 12, paused: false, upcoming: [:], location: .makkah,
                              method: .ummAlQura, hanafiAsr: false, resetsAtFajr: false, hijriAdjustment: 0,
                              ramadanLength: [:], prayerDay: day, prayed: [.fajr, .dhuhr], place: "الكهف")       // not Quran.shared: the mushaf is a lot to load for a placeholder
    }
}
