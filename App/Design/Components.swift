import SwiftUI
import WirdCore

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Palette.line, lineWidth: 1))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardBackground(padding: padding)) }
}

struct SectionHeader: View {
    let title: String
    var trailing: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Typo.title).foregroundStyle(Palette.ink)
            Spacer()
            if let trailing { Text(trailing).font(Typo.caption).foregroundStyle(Palette.ink2) }
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Palette.ink
    var text: Color = Palette.paper
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(fill, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.bodyBold)
            .foregroundStyle(Palette.ink2)
            .padding(.vertical, 10)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Initial-letter avatar for circle members.
struct Avatar: View {
    let name: String
    let colorIndex: Int
    var size: CGFloat = 32
    var ring: Color? = nil

    var body: some View {
        Text(String(name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "أم ", with: "").replacingOccurrences(of: "أبو ", with: "").prefix(1)))
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Palette.member(colorIndex), in: Circle())
            .overlay { if let ring { Circle().stroke(ring, lineWidth: 2) } }
    }
}

/// A thin bar of beads, one per day of the month (Ramadan) or per item.
struct BeadBar: View {
    let total: Int
    let filled: Int
    var current: Int? = nil
    var fill: Color = Palette.dawn

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...max(1, total), id: \.self) { i in
                Capsule()
                    .fill(i == current ? Palette.ink : (i <= filled ? fill : Palette.line))
                    .frame(height: 4)
            }
        }
    }
}

struct StreakChip: View {
    let days: Int
    var body: some View {
        HStack(spacing: 6) {
            StarShape().fill(Palette.dawn).frame(width: 13, height: 13)
            Text(days == 0 ? "ابدأ اليوم" : Copy.Common.days(days))
                .font(Typo.captionBold)
                .foregroundStyle(Palette.ink)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Palette.card, in: Capsule())
        .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Copy.Home.streak(days))
    }
}

extension Date {
    /// "5:12" in the given time zone, Western digits (as on Gulf phones' clocks).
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
        return "\(f.string(from: gregorian)) \(hijri.day.ar) \(monthName(hijri.month))"
    }

    static func gregorian(_ date: Date, tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.timeZone = tz
        f.dateFormat = "d MMMM y"
        return ArabicNumerals.convert(f.string(from: date))
    }

    static func monthName(_ m: Int) -> String {
        ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة",
         "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"][max(0, min(11, m - 1))]
    }

    /// "١:٢٠ س" style countdown: hours and minutes until a date.
    static func countdown(from now: Date, to date: Date) -> String {
        let minutes = max(0, Int(date.timeIntervalSince(now) / 60))
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m.ar) د" }
        return "\(h.ar):\(String(format: "%02d", m).arabicDigits) س"
    }
}

extension String {
    var arabicDigits: String { ArabicNumerals.convert(self) }
}
