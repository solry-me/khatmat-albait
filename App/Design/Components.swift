import SwiftUI
import UIKit
import WirdCore

// MARK: Cards

/// A card: frosted glass over the sky backdrop (GLASS.md), rounded concentric with the screen, a
/// bright rim along its top. No ink outline and no step: those said "sticker" and "press me".
/// A `fill` other than the card face tints the frost; a `stroke` other than the default is a
/// meaningful ring (a chosen option's saffron), drawn 2 pt.
struct StickerCard: ViewModifier {
    var padding: CGFloat = 16
    var fill: Color = Palette.card
    var radius: CGFloat = Metrics.cardRadius
    var lift: CGFloat = 4
    var stroke: Color = Palette.edge

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .frosted(radius: radius, tint: fill == Palette.card ? nil : fill.opacity(0.55))
            .overlay {
                if stroke != Palette.edge { shape.strokeBorder(stroke, lineWidth: 2) }
            }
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
    func sticker(padding: CGFloat = 16, fill: Color = Palette.card, radius: CGFloat = Metrics.cardRadius, lift: CGFloat = 4,
                 stroke: Color = Palette.edge) -> some View {
        modifier(StickerCard(padding: padding, fill: fill, radius: radius, lift: lift, stroke: stroke))
    }
    func dashed(padding: CGFloat = 16, radius: CGFloat = Metrics.cardRadius, color: Color = Palette.ink3) -> some View {
        modifier(DashedCard(padding: padding, radius: radius, color: color))
    }
}

extension View {
    /// Keep compact screens and sheets in place when they fit. With larger text, make the
    /// entire stack reachable instead of compressing it into the fixed presentation height.
    func scrollIfTooTall() -> some View {
        ViewThatFits(in: .vertical) {
            self
            ScrollView { self }
        }
    }
}

// MARK: Buttons

/// The screen's one main action: a capsule of saffron-stained Liquid Glass (Apple's prominent glass),
/// dark words on it. The glass flexes and lights up under the finger.
struct PrimaryButtonStyle: ButtonStyle {
    var fill: Color = Palette.saffron
    var text: Color = Palette.onAccent
    var height: CGFloat = 56
    /// Kept for call sites; every main action is a capsule now (concentric with the screen).
    var radius: CGFloat = 28
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(Typo.display(18))
            .foregroundStyle(text)
            .padding(.top, 2)       // Baloo sits high in its line box
            // A floor, not a fixed height: with large text the words wrap and the capsule grows
            // with them instead of spilling over its edges. At the default size nothing changes.
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .frame(minHeight: height)
            .contentShape(Capsule())
            .glassSurface(in: Capsule(), tint: fill)
            // Disabled looked exactly like ready (r44: «الانضمام» before any code was typed).
            .opacity(isEnabled ? 1 : 0.45)
            .modifier(PressGive(pressed: pressed))
            .sensoryFeedback(.impact(weight: .light), trigger: pressed) { _, new in new }
    }
}

/// Before iOS 26 the glass can't answer the finger, so the control gives a little instead.
struct PressGive: ViewModifier {
    let pressed: Bool
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
        } else {
            content
                .scaleEffect(pressed ? 0.97 : 1)
                .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
        }
    }
}

/// A second action beside the main one: Liquid Glass with ink words, clear over a painted screen's
/// sky and stained sand on the plain page (`Palette.control`), where clear glass on a white card
/// couldn't be seen.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 54
    var radius: CGFloat = 27
    /// False for a small pill that hugs its words (Home's way into the last ten nights).
    var fullWidth = true
    @Environment(\.skySurface) private var sky

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.display(17))
            .foregroundStyle(Palette.ink)
            .padding(.top, 2)
            // A floor, not a fixed height, so large text grows the capsule (as PrimaryButtonStyle).
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            // Never under Apple's 44 pt touch target (Last Ten's pill asked for 36).
            .frame(minHeight: max(44, height))
            .contentShape(Capsule())
            .glassSurface(in: Capsule(), tint: sky ? nil : Palette.control)
            .modifier(PressGive(pressed: configuration.isPressed))
    }
}

/// A choice among a few (pause length, which prayers): glass capsules (clear over a painting's sky,
/// sand on the plain page), the chosen one stained saffron. Put a row of them in a `GlassGroup` so
/// the stain slides between them.
struct ChoiceChipStyle: ButtonStyle {
    var on: Bool
    var height: CGFloat = 44
    @Environment(\.skySurface) private var sky
    /// iOS's Differentiate Without Color: the chosen chip also wears a bare check, since saffron
    /// and sand are only 1.5:1 apart by day (r39 #14).
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            if on && withoutColour {
                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy))
                    .accessibilityHidden(true)
            }
            configuration.label
        }
            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
            // Four or five share a row, so a long word at a large text size shrinks a little rather
            // than end in «…».
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            // Never under Apple's 44 pt touch target (settings' prayer chips asked for 36).
            .frame(minHeight: max(44, height))
            .contentShape(Capsule())
            .glassSurface(in: Capsule(), tint: on ? Palette.saffron : (sky ? nil : Palette.control))
            .modifier(PressGive(pressed: configuration.isPressed))
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Back, at the top of a flow (onboarding, the pause): a round glass button with the chevron, the
/// same everywhere. Sheets have none; they close with their handle (`paperSheet`).
struct BackTile: View {
    var symbol = "chevron.right"      // points right: "back" in Arabic
    var label: String = Copy.Common.back
    var action: () -> Void

    var body: some View {
        GlassIconButton(symbol: symbol, label: label, size: 46, action: action)
    }
}

struct QuietButtonStyle: ButtonStyle {
    /// Ink under the main action, on the wash's deep foot; `Palette.redInk` when it removes
    /// something (a member, at the end of their row), as an action row would be.
    var color: Color = Palette.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.bodyBold)
            .foregroundStyle(color)
            .padding(.vertical, 10)
            // The whole line answers the finger, at least 44 pt each way: only the letters did, and
            // a short word («تجاوُز») was 31 pt wide (r39 #16).
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A tile you tap in the content (a prayer, a juz): it gives a little under the finger. (It used to
/// stand on a hard step; the step is gone with the sticker look.)
struct StepButtonStyle: ButtonStyle {
    var radius: CGFloat = 16
    var lift: CGFloat = 3
    var edge: Color = Palette.lift
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// A toggle that lies flat (the deeds of the night, the six fasts): it only gives a little when pressed.
struct FlatPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: One look for each job (design/CONSISTENCY.md). Screens build from these; they don't restyle them.

/// The top of a screen: its title (always `Typo.screenTitle`) and an optional line under it, laid
/// out like Home's header and Sukoon's: the title at the start. On a sheet there's no tile (the
/// sheet's handle closes it); in a flow there's the back tile (the sky chevron), which points back,
/// so it comes first, before the title. Nothing ever stacks under a tile.
struct ScreenHeader: View {
    enum Tile {
        case none
        case back(() -> Void)
    }

    let title: String
    var subtitle: String? = nil
    var tile: Tile = .none

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            if case let .back(action) = tile {
                BackTile(action: action)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.screenTitle).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    // Ink, a little softened: grey ink2 sinks into a coloured sky.
                    Text(subtitle).font(Typo.ui(14, .medium)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// A display (a month, totals, the du'a): a frosted card. Never pressed.
struct Panel: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frosted(radius: Metrics.heroRadius)
    }
}

extension View {
    func panel(padding: CGFloat = 16) -> some View { modifier(Panel(padding: padding)) }
}

/// The one badge: a count, a state or a note on a card («١٢ / ٢١», «لعلّها ليلة القدر»,
/// «٧ أيام متتالية»). One size and one font everywhere; flat, with no outline (an outline with a
/// lift means "press me"). Its tone says what it is, by the app's colour meanings:
/// - `.going`: soft saffron, a count still going (or a few things chosen);
/// - `.done`: palm, done;
/// - `.light`: saffron, light and the streak (the odd nights, the streak, lit windows, Eid, an offer);
/// - `.plus`: lilac, Plus;
/// - `.plain`: plaster, a neutral note.
struct Badge: View {
    enum Tone { case going, done, plus, plain }

    let text: String
    var tone: Tone = .going
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            // The words say it; VoiceOver would read the symbol's English name first.
            if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)).accessibilityHidden(true) }
            Text(text).font(Typo.display(15)).padding(.top, 2)     // Baloo sits high in its line box
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 12)
        .frame(minHeight: 30)       // grows with large text instead of spilling out of its capsule
        .background(background, in: Capsule())
        .fixedSize()
    }

    private var background: Color {
        switch tone {
        case .going: return Palette.saffronSoft
        case .done: return Palette.palmSoft
        case .plus: return Palette.lilac
        case .plain: return Palette.well
        }
    }

    private var foreground: Color {
        switch tone {
        case .going: return Palette.onSaffronSoft
        case .plus: return Palette.onAccent
        case .done, .plain: return Palette.ink
        }
    }
}

/// A fact said in words, with no pill around it: the streak under «تقبّل الله», the days before
/// Ramadan. (The solid saffron pill with a star read as a second button beside the saffron one and
/// as a sticker: the owner, 18 Dec 2026, "i dont like the badge here". Saffron is for what you press.)
struct NoteLine: View {
    let text: String
    var size: CGFloat = 15
    var align: TextAlignment = .center
    /// Ink 2 on a card; over a painted wash use `Palette.ink.opacity(0.8)` (ink 2 measured 2.9:1 on
    /// the completion screen's peach).
    var color: Color = Palette.ink2

    var body: some View {
        Text(text)
            .font(Typo.ui(size, .medium))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The check of a list row, as in iOS's own lists: a bare checkmark at the row's end, never a
/// badge in a circle (owner, 17 Dec 2026: "i hate the green circle tick fundamentally"). `.done` is
/// palm (a sura read, a member's reading), `.chosen` is the deep saffron of the tab bar (the city,
/// an option, a plan, what Plus includes). Tiles never carry it: a tile fills when done
/// (`DeedTile`), a prayer's sky lights up (`PrayerStep`), a face's ring closes (`FaceRing`).
struct ListCheck: View {
    enum Kind { case done, chosen }
    var kind: Kind = .done
    var size: CGFloat = 16

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(kind == .done ? Palette.palmDeep : Palette.tabTint)
            .accessibilityHidden(true)
    }
}

/// One day (the record's month, the six fasts of Shawwal): a rounded square with its number. A day
/// is either lit or not, and only lit days draw the eye:
/// - `.done`: lit saffron.
/// - `.quiet`: not lit, a soft well in the card (missed, or still to come when `later`, its number faint).
/// - `.open`: dashed, a day you still mark yourself (a fast of Shawwal not kept yet).
/// - `.paused`: plaster, a day the plan was paused.
/// Today wears a neutral ring (never a yellow one).
struct DayTile: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    enum Mark { case done, quiet, open, paused }
    /// The number of a day still to come. `ink3` measured 2.85:1 on the well by day, under the 3:1
    /// a large numeral needs; this holds about 3.7:1 there and 3.3:1 lower on the deeper wash, and
    /// stays a clear step fainter than a past day's `ink2` (4.7:1), so days to come still recede.
    /// It is grey, not saffron or palm, so it never reads as lit or done. Night keeps `ink3`
    /// (3.3–4.2:1 on the navy well).
    static let laterInk = Color(light: 0x72695F, dark: 0xA3A19C)
    let number: Int
    let mark: Mark
    var today = false
    var later = false
    /// Fills the width it's given (a row of six) instead of a fixed square.
    var stretch = false
    var size: CGFloat = 42

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        HStack(spacing: 3) {
            Text(number.ar)
                .font(Typo.display(16))
                // A fixed grid: at large text sizes the number shrinks to stay inside its tile.
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.top, 3)       // Baloo sits high in its line box
            if differentiate && mark == .paused {
                Image(systemName: "pause.fill")
                    .font(.caption.bold())
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(mark == .done ? Palette.onAccent : (today ? Palette.ink : (later ? Self.laterInk : Palette.ink2)))
        .frame(width: stretch ? nil : size, height: size)
        .frame(maxWidth: stretch ? .infinity : nil)
        .background {
            switch mark {
            case .done: shape.fill(Palette.saffron)
            case .paused: shape.fill(Color(light: 0x5A4220, 0.18, dark: 0xFFFFFF, 0.22))
            case .quiet: shape.fill(Palette.well)     // every quiet day alike; the number says past or to come
            case .open: shape.fill(Palette.paper.opacity(0.001))
            }
        }
        .overlay {
            if today {
                // Today stands apart even when it's done: a neutral control-edge ring, never a
                // yellow one (the owner rejects yellow outlines, 18 Dec 2026).
                shape.strokeBorder(Palette.controlEdge, lineWidth: 2.5)
            } else if mark == .open {
                shape.strokeBorder(Palette.controlEdge, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
        }
        .contentShape(shape)
    }
}

/// A group of rows on a page (settings, the record's Plus row): a raised card, an optional title
/// and line under it, rows inside with dashed lines between.
struct GroupCard<Content: View>: View {
    var title: String? = nil
    var subtitle: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let title { Text(title).font(Typo.display(21)).foregroundStyle(Palette.ink).accessibilityAddTraits(.isHeader) }
            if let subtitle { Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2) }
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.top, title == nil ? 0 : 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(padding: title == nil ? 12 : 18, radius: Metrics.heroRadius, lift: 4)
    }
}

/// One row: a flat icon tile, a name with an optional hint, and its one control at the end
/// (‹ when it opens something in the app, ↖ outside it, a switch, or a value). A row that does
/// its thing in place, with nothing to open, is an `ActionRow`: no end mark, its name in colour.
struct ListRow<Icon: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    /// Ink for a row that names something; an `ActionRow` passes its action's colour.
    var titleColor: Color = Palette.ink
    /// For a row whose control shows a value in words (a menu picker): at accessibility text sizes
    /// the control moves under the name, as iOS's lists do, instead of squeezing it until words
    /// break mid-letter (r64).
    var stacksAtLargeText = false
    @ViewBuilder var icon: () -> Icon
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    init(title: String, subtitle: String? = nil, titleColor: Color = Palette.ink, stacksAtLargeText: Bool = false,
         @ViewBuilder icon: @escaping () -> Icon, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title; self.subtitle = subtitle; self.titleColor = titleColor
        self.stacksAtLargeText = stacksAtLargeText; self.icon = icon; self.trailing = trailing
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Typo.bodyBold).foregroundStyle(titleColor)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    var body: some View {
        Group {
            if stacksAtLargeText && typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        icon()
                        labels
                        Spacer(minLength: 0)
                    }
                    trailing()
                }
            } else {
                HStack(spacing: 12) {
                    icon()
                    labels
                    Spacer(minLength: 8)
                    trailing()
                }
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

extension ListRow where Icon == IconTile {
    init(symbol: String, color: Color? = nil, title: String, subtitle: String? = nil, stacksAtLargeText: Bool = false,
         @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, stacksAtLargeText: stacksAtLargeText,
                  icon: { IconTile(symbol: symbol, color: color, size: 40) }, trailing: trailing)
    }
}

/// A row that does its thing right where it is, with nothing to open: restoring purchases, a new
/// family code, deleting your data, leaving the house. In ink with no end mark these read as
/// labels, like the version row (r51). So, as in iOS's own lists, an action has no chevron and
/// its glyph and name take an action's colour instead of ink: the deep amber of the tab bar for
/// an ordinary one, red for one that removes something (it also asks first). Rows that open
/// something keep their ‹ or ↖, and rows that only name a value stay ink.
struct ActionRow: View {
    enum Role { case normal, destructive }

    let symbol: String
    let title: String
    var subtitle: String? = nil
    var role: Role = .normal
    let action: () -> Void

    var body: some View {
        let color = role == .destructive ? Palette.redInk : Palette.tabTint
        Button(role: role == .destructive ? .destructive : nil, action: action) {
            ListRow(title: title, subtitle: subtitle, titleColor: color) {
                IconTile(symbol: symbol, size: 40, glyph: color)
            } trailing: {
                EmptyView()
            }
        }
        .buttonStyle(.plain)
    }
}

/// Text with the word «بلس» in Plus's own colour: Plus is marked by its name, not a glyph. A lilac
/// "+" tile stood for it, but a plus sign says "add" (owner, 19 Dec 2026: "whats that dumb plus sign").
func plusNamed(_ string: String) -> Text {
    var line = AttributedString(string)
    if let plus = line.range(of: Copy.Paywall.plusShort) {
        line[plus].swiftUI.foregroundColor = Palette.lilacInk
    }
    return Text(line)
}

/// The row that offers Plus, wherever it's offered: its name with «بلس» in lilac, a line under it,
/// and the chevron. It stands in a card of its own, so it needs no icon tile.
struct PlusRow: View {
    let title: String
    var subtitle: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    plusNamed(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Chevron()
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The line between rows: a hairline, as in Apple's lists (dashes are kept for notes still to do).
struct DashedDivider: View {
    var color: Color = Palette.line
    var lineWidth: CGFloat = 1.5

    var body: some View {
        Rectangle()
            .fill(Palette.well)
            .frame(height: 1)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
        }
    }
}

/// Every switch in the app: Apple's own (it turns to glass while you drag it), palm when on.
/// The label is drawn only when asked (`showsLabel`); otherwise it is the switch's spoken name.
struct SwitchStyle: ToggleStyle {
    var showsLabel = false
    /// The colour when on, where palm doesn't stand off the card: on the lock's teal card palm was
    /// 1.45:1 against the teal (r39 #5), so it takes the teal card's saffron.
    var onTint: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            if showsLabel {
                configuration.label
                Spacer(minLength: 8)
            }
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(onTint ?? Palette.palm)
        }
        .sensoryFeedback(.selection, trigger: configuration.isOn)
    }
}

/// Opens a screen inside the app. Hidden from VoiceOver: the row is already a button, and the
/// symbol would be read out as "back" inside every row's label.
struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
            .accessibilityHidden(true)
    }
}

/// Opens something outside the app. Hidden from VoiceOver: the row is a link, which says so.
struct OutArrow: View {
    var body: some View {
        Image(systemName: "arrow.up.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
            .accessibilityHidden(true)
    }
}

/// The streak's mark, everywhere it appears: the Najdi star, cream with an ink line.
struct NajdiStar: View {
    var size: CGFloat = 19
    var body: some View {
        StarShape().fill(Palette.onNight).overlay(StarShape().stroke(Palette.onAccent, lineWidth: 2))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A choice on a page (onboarding's options, the goal): a frosted card; once chosen its frost turns
/// soft saffron with a saffron ring and the check at the end.
struct OptionCard<Icon: View>: View {
    let title: String
    var detail: String? = nil
    let selected: Bool
    var multi = false
    @ViewBuilder var icon: () -> Icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                icon()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Typo.ui(17, .bold)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail { Text(detail).font(Typo.caption).foregroundStyle(Palette.ink2) }
                }
                Spacer(minLength: 6)
                ListCheck(kind: .chosen).opacity(selected ? 1 : 0)
            }
            .modifier(OptionBackground(selected: selected))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension OptionCard where Icon == EmptyView {
    init(title: String, detail: String? = nil, selected: Bool, multi: Bool = false, action: @escaping () -> Void) {
        self.init(title: title, detail: detail, selected: selected, multi: multi, icon: { EmptyView() }, action: action)
    }
}

/// Options are frosted cards; the chosen one's frost turns saffron and its check shows. No ring:
/// a yellow outline on a card is what the owner keeps rejecting (18 Dec 2026).
struct OptionBackground: ViewModifier {
    let selected: Bool
    func body(content: Content) -> some View {
        content
            .padding(14)
            .frosted(radius: 20, tint: selected ? Palette.saffronSoft.opacity(0.85) : nil)
            .animation(.easeOut(duration: 0.15), value: selected)
    }
}

/// A choice between two or three short options: Apple's segmented control (its thumb turns to
/// glass while you slide it).
struct Segments<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        Picker("", selection: $selection) {
            ForEach(options.indices, id: \.self) { i in
                Text(options[i].title).tag(options[i].value)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: Small pieces

struct SectionHeader: View {
    let title: String
    var trailing: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Typo.display(17)).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let trailing { Text(trailing).font(Typo.caption).foregroundStyle(Palette.ink2) }
        }
    }
}

/// The five prayers in the same order and at the same text-size breakpoint on Home, in setup and in Settings.
struct PrayerChoices<Choice: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var columnSpacing: CGFloat = 0
    @ViewBuilder var choice: (Int, PrayerSlot, Bool) -> Choice

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) { prayers(asRows: true) }
        } else {
            HStack(alignment: .top, spacing: columnSpacing) { prayers(asRows: false) }
        }
    }

    private func prayers(asRows: Bool) -> some View {
        ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
            choice(i, slot, asRows).frame(maxWidth: .infinity)
        }
    }
}

/// The ready plan's row, also used for prayer choices at accessibility sizes.
/// Keep the sky beside the words when the page count needs its own line.
struct PrayerAllocationRow: View {
    let slot: PrayerSlot
    let title: String
    let pages: Int
    var time: String?
    var lit = true
    var titleColor: Color = Palette.ink

    private var labels: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(Typo.bodyBold).foregroundStyle(titleColor)
            if let time {
                Text(time).font(Typo.small).foregroundStyle(Palette.ink2)
            }
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            PrayerSky(slot: slot, side: 34)
                .saturation(lit ? 1 : 0.25)
                .opacity(lit ? 1 : 0.5)
                .glassRim(radius: 10)
                .accessibilityHidden(true)
            if pages > 0 {
                let count = Text(Copy.Common.pages(pages)).font(Typo.display(15)).foregroundStyle(Palette.ink)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        labels.fixedSize()
                        Spacer(minLength: 0)
                        count.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        labels
                        count
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                labels.fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A slim remaining track and a thicker fill, separated so the endpoint is visible
/// even when the two colours have similar luminance. Leading is the right in Arabic.
struct ReadingProgressBar: View {
    let fraction: Double
    let fill: Color
    var track: Color = Palette.progressTrack
    let height: CGFloat

    var body: some View {
        GeometryReader { g in
            let width = g.size.width
            let filled = fraction > 0 ? min(width, max(height, width * CGFloat(fraction))) : 0
            let gap = filled > 0 ? min(3, width - filled) : 0
            HStack(spacing: gap) {
                Capsule().fill(fill).frame(width: filled, height: height)
                Capsule().fill(track).frame(height: height / 2)
            }
        }
        .frame(height: height)
    }
}

/// The same palm bar for your khatmah on Home and the family's shared one.
struct KhatmahBar: View {
    let fraction: Double

    var body: some View {
        ReadingProgressBar(fraction: fraction, fill: Palette.palmDeep, height: 10)
            .animation(.easeInOut(duration: 0.6), value: fraction)
    }
}

/// Reading progress on the teal sura and lock cards.
struct SlimProgress: View {
    let value: Double

    var body: some View {
        ReadingProgressBar(fraction: value, fill: Palette.saffronOnTeal, track: Palette.progressTrackOnTeal, height: 8)
            .animation(.spring(response: 0.5, dampingFraction: 0.85), value: value)
            .accessibilityHidden(true)
    }
}

/// A small label on a card corner: a saffron capsule.
struct TapeLabel: View {
    let text: String
    var color: Color = Palette.saffron
    var angle: Double = 0

    var body: some View {
        Text(text)
            .font(Typo.smallBold)
            .foregroundStyle(Palette.onAccent)
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(Capsule().fill(color))
            .rotationEffect(.degrees(angle))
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
            .padding(ring == nil ? 0 : 2.5)
            .background { if let ring { Circle().fill(ring) } }
            // Every face appears beside its name (or inside an element that says it), so VoiceOver
            // skips the picture rather than read the name twice.
            .accessibilityHidden(true)
    }
}

/// A control in a screen's top corner: clear Liquid Glass floating over the picture, its glyph or
/// count in ink. `color` is the glyph's colour when it means something (the streak's light).
struct HeaderTile<Content: View>: View {
    var color: Color
    var action: () -> Void
    @ViewBuilder var label: () -> Content

    var body: some View {
        Button(action: action) {
            label()
                .foregroundStyle(Palette.ink)
                .frame(minWidth: 46)
                .frame(height: 46)
                .contentShape(Capsule())
                .glassSurface(in: Capsule())
        }
        .buttonStyle(GlassPressStyle())
    }
}

/// The streak in the Home header: the Najdi star and the days, on glass. Opens the record.
/// Always with its number: before the first day it's an unlit star and «٠».
struct StreakTile: View {
    let days: Int
    var action: () -> Void

    var body: some View {
        HeaderTile(color: Palette.saffron, action: action) {
            HStack(spacing: 7) {
                if days == 0 {
                    StarShape().stroke(Palette.ink3, lineWidth: 2).frame(width: 19, height: 19)
                } else {
                    NajdiStar()
                }
                Text(days == 0 ? 0.ar : Copy.Common.days(days))
                    .font(Typo.display(17))
                    .foregroundStyle(Palette.ink)
                    // The header's glass is a fixed 46 pt: large text shrinks inside it.
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 3)       // Baloo sits high in its line box
            }
            .padding(.horizontal, 14)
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
        return "\(f.string(from: gregorian)) \(hijri.day.ar) \(monthName(hijri.month, genitive: true))"
    }

    static func gregorian(_ date: Date, tz: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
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

// MARK: Icons


/// A flat tile holding an SF Symbol, beside a row's name. Neutral (plaster, ink glyph) unless its
/// colour means something by the app's colour meanings (lilac: Plus): a colour that means nothing
/// is noise. Content, so flat and unoutlined.
struct IconTile: View {
    let symbol: String
    var color: Color? = nil
    var size: CGFloat = 46
    /// The glyph's colour on the neutral well when it carries meaning: an `ActionRow` colours its
    /// glyph and name alike, as iOS does a button's label in a list.
    var glyph: Color? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(glyph ?? (color == nil ? Palette.ink : Palette.onAccent))
            .frame(width: size, height: size)
            .background(shape.fill(color ?? Palette.well))
            .accessibilityHidden(true)
    }
}

/// An icon beside a choice or a fact: the app's one icon style (the consistency audit, 17 Dec 2026:
/// paint places, use SF Symbols for icons). An SF Symbol, semibold, in ink on a quiet well, or one
/// of the app's own glyphs drawn in SF Symbols' weight (`glyph-*`, template images) where SF
/// Symbols has nothing that means it. The old thick-outlined cartoon stickers are retired; `name`
/// is kept for call sites.
struct StickerIcon: View {
    let name: String
    var fallback: String = "circle.fill"
    var color: Color = Palette.saffron
    var size: CGFloat = 46

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        Group {
            if fallback.hasPrefix("glyph-") {
                Image(fallback).renderingMode(.template).resizable().scaledToFit()
                    .frame(width: size * 0.5, height: size * 0.5)
            } else {
                Image(systemName: fallback)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
            }
        }
        .foregroundStyle(Palette.ink)
        .frame(width: size, height: size)
        .background(Palette.well, in: shape)
        .accessibilityHidden(true)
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
