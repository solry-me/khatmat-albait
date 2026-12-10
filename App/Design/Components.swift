import SwiftUI
import UIKit
import WirdCore

// MARK: Cards

/// A tactile card: crisp 2pt ink outline and a hard offset edge, like a sticker on paper.
struct StickerCard: ViewModifier {
    var padding: CGFloat = 16
    var fill: Color = Palette.card
    var radius: CGFloat = Metrics.cardRadius
    var lift: CGFloat = 4

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Palette.edge, lineWidth: 2))
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Palette.lift).offset(y: lift))
            .padding(.bottom, lift)
    }
}

/// A card for things still to do: dashed outline, no fill.
struct DashedCard: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = Metrics.cardRadius
    var color: Color = Palette.ink3

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Palette.card.opacity(0.4)))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(color, style: StrokeStyle(lineWidth: 2, dash: [7, 5])))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(StickerCard(padding: padding)) }
    func sticker(padding: CGFloat = 16, fill: Color = Palette.card, radius: CGFloat = Metrics.cardRadius, lift: CGFloat = 4) -> some View {
        modifier(StickerCard(padding: padding, fill: fill, radius: radius, lift: lift))
    }
    func dashed(padding: CGFloat = 16, radius: CGFloat = Metrics.cardRadius, color: Color = Palette.ink3) -> some View {
        modifier(DashedCard(padding: padding, radius: radius, color: color))
    }
}

// MARK: Buttons

/// Raised "step" button: a coloured face with an ink outline sitting on a hard edge.
/// Pressing pushes the face down onto the edge.
struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Palette.saffron
    var text: Color = Palette.onAccent
    var height: CGFloat = 58
    var radius: CGFloat = 20

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(Typo.display(18))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(fill.edgeShade, lineWidth: 2))
            .offset(y: pressed ? 5 : 0)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill.edgeShade).offset(y: 5))
            .padding(.bottom, 5)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
            .sensoryFeedback(.impact(weight: .light), trigger: pressed) { _, new in new }
    }
}

/// Secondary button: flat, paper face and ink outline. Only the main action on a screen is raised,
/// so the raised look doesn't repeat everywhere.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 54
    var radius: CGFloat = 20

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        configuration.label
            .font(Typo.display(17))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(shape.fill(configuration.isPressed ? Palette.plaster : Palette.card))
            .overlay(shape.strokeBorder(Palette.edge, lineWidth: 2))
            .contentShape(shape)
    }
}

/// A choice among a few (pause length, which prayers): a flat outlined capsule, filled when chosen.
struct ChoiceChipStyle: ButtonStyle {
    var on: Bool
    var height: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(Capsule().fill(on ? Palette.saffron : (configuration.isPressed ? Palette.plaster : Palette.card)))
            .overlay(Capsule().strokeBorder(on ? Palette.saffron.edgeShade : Palette.edge, lineWidth: 2))
            .contentShape(Capsule())
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Back (or close) at the top of a screen, after Sukoon's: a coloured rounded square, raised.
struct BackTile: View {
    var symbol = "chevron.right"      // points right: "back" in Arabic
    var color: Color = Palette.saffron
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 50, height: 50)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(color))
                .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(color.edgeShade, lineWidth: 2))
        }
        .buttonStyle(StepButtonStyle(radius: 15, lift: 3, edge: color.edgeShade))
        .accessibilityLabel(label)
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

/// Small raised square button (prayer steps, juz windows, chips).
struct StepButtonStyle: ButtonStyle {
    var radius: CGFloat = 16
    var lift: CGFloat = 3
    /// The colour of the edge underneath: the shadow for neutral faces, `fill.edgeShade` for coloured ones.
    var edge: Color = Palette.lift
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .offset(y: pressed ? lift : 0)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(edge).offset(y: lift))
            .padding(.bottom, lift)
            .animation(.spring(response: 0.16, dampingFraction: 0.7), value: pressed)
    }
}

// MARK: Small pieces

struct SectionHeader: View {
    let title: String
    var trailing: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Typo.display(17)).foregroundStyle(Palette.ink)
            Spacer()
            if let trailing { Text(trailing).font(Typo.caption).foregroundStyle(Palette.ink2) }
        }
    }
}

/// A small tilted label stuck on a card corner: marigold with a crisp outline and hard edge.
struct TapeLabel: View {
    let text: String
    var color: Color = Palette.saffron
    var angle: Double = -4

    var body: some View {
        Text(text)
            .font(Typo.smallBold)
            .foregroundStyle(Palette.onAccent)
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(color.edgeShade, lineWidth: 2))
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.edgeShade).offset(y: 2))
            .rotationEffect(.degrees(angle))
    }
}

/// Pill badge with an ink outline.
struct Badge: View {
    let text: String
    var fill: Color = Palette.saffron
    var textColor: Color = Palette.onAccent
    var icon: String?

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 10, weight: .bold)) }
            Text(text).font(Typo.smallBold)
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 9).padding(.vertical, 4)
        // A label, so flat and without an outline: outlines with a raised edge mean "press me".
        .background(fill, in: Capsule())
    }
}

/// Sadu weaving band: alternating triangles in red, ink and cream.
struct SaduBand: View {
    var height: CGFloat = 10
    var body: some View {
        Canvas { ctx, size in
            let w = height
            var x: CGFloat = 0
            var i = 0
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xF6EBD6)))
            while x < size.width {
                var up = Path()
                up.move(to: CGPoint(x: x, y: size.height))
                up.addLine(to: CGPoint(x: x + w / 2, y: 0))
                up.addLine(to: CGPoint(x: x + w, y: size.height))
                up.closeSubpath()
                ctx.fill(up, with: .color(i % 3 == 2 ? Color(hex: 0x2B211A) : Color(hex: 0xA8392B)))
                x += w
                i += 1
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Illustrated family avatar (falls back to an initial on a colour disc).
struct Avatar: View {
    let name: String
    let colorIndex: Int
    var kind: AvatarKind? = nil
    var size: CGFloat = 34
    var ring: Color? = Palette.card

    var body: some View {
        let k = kind ?? AvatarKind.forIndex(colorIndex)
        Image(k.asset)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().stroke(Palette.edge, lineWidth: 2))
            .padding(ring == nil ? 0 : 2)
            .background { if let ring { Circle().fill(ring) } }
            .accessibilityLabel(name)
    }
}

/// A coloured raised tile in a screen's header, after Sukoon's settings button: a solid colour,
/// an outline and a hard edge in a deeper shade of that colour, and a bold glyph or count in ink.
struct HeaderTile<Content: View>: View {
    var color: Color
    var action: () -> Void
    @ViewBuilder var label: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            label()
                .foregroundStyle(Palette.onAccent)
                .frame(minWidth: 46)
                .frame(height: 46)
                .background(shape.fill(color))
                .overlay(shape.strokeBorder(color.edgeShade, lineWidth: 2))
                .contentShape(shape)
        }
        .buttonStyle(StepButtonStyle(radius: 14, lift: 3, edge: color.edgeShade))
    }
}

/// The streak in the Home header: the Najdi star and the days, on saffron. Opens the record.
struct StreakTile: View {
    let days: Int
    var action: () -> Void

    var body: some View {
        HeaderTile(color: Palette.saffron, action: action) {
            HStack(spacing: 7) {
                StarShape().fill(Palette.onNight).overlay(StarShape().stroke(Palette.onAccent, lineWidth: 2))
                    .frame(width: 19, height: 19)
                Text(days == 0 ? Copy.Home.startToday : Copy.Common.days(days))
                    .font(Typo.display(17))
                    .padding(.top, 3)       // Baloo sits high in its line box
            }
            .padding(.horizontal, 13)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.streak(days))
        .accessibilityHint(Copy.Record.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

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

/// The house's plaster wall (cut from the lower wall of the house painting, so the record and the
/// onboarding windows sit on the same wall as the family house).
struct PlasterWall: View {
    var body: some View {
        Color(hex: 0xFAB664)
            .overlay { Image(Art.wallPlaster).resizable().scaledToFill() }
            .clipped()
            .accessibilityHidden(true)
    }
}

// MARK: Icons

extension Color {
    /// The ink that reads on this fill in the current theme: near-black on light fills, cream on
    /// dark ones (the soft fills turn dark at night).
    func readableInk(in environment: EnvironmentValues) -> Color {
        let c = resolve(in: environment)          // linear sRGB
        let luminance = 0.2126 * Double(c.red) + 0.7152 * Double(c.green) + 0.0722 * Double(c.blue)
        return luminance > 0.185 ? Palette.onAccent : Palette.onNight
    }
}

/// A coloured tactile tile holding an SF Symbol (fallback when a sticker isn't available).
struct IconTile: View {
    let symbol: String
    var color: Color = Palette.saffron
    var size: CGFloat = 46
    @Environment(\.self) private var environment

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(color.readableInk(in: environment))
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(color))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).stroke(color.edgeShade, lineWidth: 2))
            // Decoration, so flat: only pressable things get the raised edge (see design/PRESSABLE.md).
            .accessibilityHidden(true)
    }
}

/// One of the generated sticker icons (flat, thick outline), or a symbol tile if it's missing.
struct StickerIcon: View {
    let name: String
    var fallback: String = "circle.fill"
    var color: Color = Palette.saffron
    var size: CGFloat = 46

    var body: some View {
        if !name.isEmpty, UIImage(named: name) != nil {
            Image(name).resizable().scaledToFit()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        } else {
            IconTile(symbol: fallback, color: color, size: size * 0.9)
        }
    }
}

/// A big sticker that floats gently above a soft shadow (onboarding headers).
struct FloatingSticker: View {
    let name: String
    var size: CGFloat = 104
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            Ellipse().fill(Palette.edge.opacity(0.12))
                .frame(width: size * 0.7, height: size * 0.12)
                .blur(radius: 4)
                .offset(y: 10)
            if reduceMotion {
                StickerIcon(name: name, fallback: "sparkles", size: size)
            } else {
                StickerIcon(name: name, fallback: "sparkles", size: size)
                    .phaseAnimator([0.0, 1.0]) { view, t in
                        view.offset(y: -6 * t).rotationEffect(.degrees(-2 + 4 * t))
                    } animation: { _ in .easeInOut(duration: 1.9) }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
