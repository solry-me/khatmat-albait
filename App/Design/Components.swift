import SwiftUI
import UIKit
import WirdCore

// MARK: Cards

/// A tactile card: crisp 2pt ink outline and a hard offset edge, like a sticker on paper. At night
/// a card stands out by its lighter face and a quiet outline, with no step: a step in the dark reads
/// as "press me", and only pressable things have one (their button styles draw it).
struct StickerCard: ViewModifier {
    var padding: CGFloat = 16
    var fill: Color = Palette.card
    var radius: CGFloat = Metrics.cardRadius
    var lift: CGFloat = 4
    var stroke: Color = Palette.edge
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let step = scheme == .dark ? 0 : lift
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .background(shape.fill(fill))
            .overlay(shape.stroke(stroke, lineWidth: Palette.outline(scheme)))
            .background(shape.fill(Palette.lift).offset(y: step))
            .padding(.bottom, step)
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
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill.stepShade).offset(y: 5))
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

/// Back or close at the top of a screen, after Sukoon's: a raised sky tile, the same everywhere.
/// Sky is the colour of getting out: a chevron goes back in a flow (onboarding, the pause), ✕
/// closes a sheet. Never another colour, size or shape.
struct BackTile: View {
    var symbol = "chevron.right"      // points right: "back" in Arabic
    var label: String = Copy.Common.back
    var action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 50, height: 50)
                .background(shape.fill(Palette.sky))
                .overlay(shape.strokeBorder(Palette.sky.edgeShade, lineWidth: 2))
        }
        .buttonStyle(StepButtonStyle(radius: 15, lift: 3, edge: Palette.sky.stepShade))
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
/// out like Home's header and Sukoon's: the title at the start, a tile at the far end. On a sheet the
/// tile is the close tile (the sky ✕) at the far end; in a flow it's the back tile (the sky chevron),
/// which points back, so it comes first, before the title. Nothing ever stacks under a tile.
struct ScreenHeader: View {
    enum Tile {
        case none
        case close(() -> Void)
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
                if let subtitle {
                    Text(subtitle).font(Typo.ui(14, .medium)).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if case let .close(action) = tile {
                CloseTile(action: action)
            }
        }
    }
}

/// Closes a sheet, on every sheet: the sky ✕ tile, at the far end of the header.
struct CloseTile: View {
    var action: () -> Void
    var body: some View {
        BackTile(symbol: "xmark", label: Copy.Common.close, action: action)
    }
}

/// A display (a month, totals, the du'a): the card face with an outline. Never raised, never pressed.
struct Panel: ViewModifier {
    var padding: CGFloat = 16
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: shape)
            .overlay(shape.strokeBorder(Palette.edge, lineWidth: Palette.outline(scheme)))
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
    enum Tone { case going, done, light, plus, plain }

    let text: String
    var tone: Tone = .going
    var icon: String? = nil
    /// The streak's star instead of a symbol.
    var star = false

    var body: some View {
        HStack(spacing: 5) {
            if star { NajdiStar(size: 15) } else if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)) }
            Text(text).font(Typo.display(15)).padding(.top, 2)     // Baloo sits high in its line box
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(background, in: Capsule())
        .fixedSize()
    }

    private var background: Color {
        switch tone {
        case .going: return Palette.saffronSoft
        case .done: return Palette.palmSoft
        case .light: return Palette.saffron
        case .plus: return Palette.lilac
        case .plain: return Palette.plaster
        }
    }

    private var foreground: Color {
        switch tone {
        case .going: return Palette.onSaffronSoft
        case .light, .plus: return Palette.onAccent
        case .done, .plain: return Palette.ink
        }
    }
}

/// The one tick. `.done` is palm: something done (a prayer, a deed of the night, a member's
/// reading). `.chosen` is saffron: a choice made (onboarding options, the plan's prayers, what Plus
/// includes). Off, it's an empty ring. Square only where several can be chosen.
struct CheckDot: View {
    enum Kind { case done, chosen }
    var kind: Kind = .done
    var on = true
    var square = false
    var size: CGFloat = 24

    var body: some View {
        let fill = kind == .done ? Palette.palm : Palette.saffron
        let shape = square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)) : AnyShape(Circle())
        ZStack {
            shape.fill(on ? fill : Palette.paper)
            shape.stroke(on ? fill.edgeShade : Palette.controlEdge, lineWidth: 2)
            if on {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.46, weight: .heavy))
                    .foregroundStyle(Palette.onAccent)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// One day (the record's month, the six fasts of Shawwal): a rounded square with its number. A day
/// is either lit or not, and only lit days draw the eye:
/// - `.done`: lit saffron.
/// - `.quiet`: not lit, a soft well in the card (missed, or still to come when `later`, its number faint).
/// - `.open`: dashed, a day you still mark yourself (a fast of Shawwal not kept yet).
/// - `.paused`: plaster, a day the plan was paused.
/// Today wears a saffron ring.
struct DayTile: View {
    enum Mark { case done, quiet, open, paused }
    let number: Int
    let mark: Mark
    var today = false
    var later = false
    /// Fills the width it's given (a row of six) instead of a fixed square.
    var stretch = false
    var size: CGFloat = 42

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        Text(number.ar)
            .font(Typo.display(16))
            .foregroundStyle(mark == .done ? Palette.onAccent : (today ? Palette.ink : (later ? Palette.ink3 : Palette.ink2)))
            .padding(.top, 3)       // Baloo sits high in its line box
            .frame(width: stretch ? nil : size, height: size)
            .frame(maxWidth: stretch ? .infinity : nil)
            .background {
                switch mark {
                case .done: shape.fill(Palette.saffron)
                case .paused: shape.fill(Palette.plaster)
                case .quiet: shape.fill(Palette.paper.opacity(0.6))     // every quiet day alike; the number says past or to come
                case .open: shape.fill(Palette.paper.opacity(0.001))
                }
            }
            .overlay {
                if today {
                    // Today stands apart even when it's done: a control-edge ring on the saffron face.
                    shape.strokeBorder(mark == .done ? Palette.controlEdge : Palette.saffron, lineWidth: 3)
                } else if mark == .done {
                    shape.strokeBorder(Palette.saffron.edgeShade, lineWidth: 2)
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
            if let title { Text(title).font(Typo.display(21)).foregroundStyle(Palette.ink) }
            if let subtitle { Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2) }
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.top, title == nil ? 0 : 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(padding: title == nil ? 12 : 18, radius: Metrics.heroRadius, lift: 4)
    }
}

/// One row: a flat icon tile, a name with an optional hint, and its one control at the end
/// (‹ when it opens something in the app, ↖ outside it, or a switch).
struct ListRow<Icon: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var icon: () -> Icon
    @ViewBuilder var trailing: () -> Trailing

    init(title: String, subtitle: String? = nil, @ViewBuilder icon: @escaping () -> Icon, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title; self.subtitle = subtitle; self.icon = icon; self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 12) {
            icon()
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

extension ListRow where Icon == IconTile {
    init(symbol: String, color: Color? = nil, title: String, subtitle: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, icon: { IconTile(symbol: symbol, color: color, size: 40) }, trailing: trailing)
    }
}

/// The row that offers Plus, wherever it's offered: the same tile, the same chevron.
struct PlusRow: View {
    let title: String
    var subtitle: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ListRow(symbol: "plus", color: Palette.lilac, title: title, subtitle: subtitle) { Chevron() }
        }
        .buttonStyle(.plain)
    }
}

/// Dashed line between rows.
struct DashedDivider: View {
    var color: Color = Palette.line
    var lineWidth: CGFloat = 1.5

    var body: some View {
        Rectangle()
            .fill(.clear)
            .frame(height: 1)
            .overlay(Line().stroke(color, style: StrokeStyle(lineWidth: lineWidth, dash: [5, 5])))
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
        }
    }
}

/// Every switch in the app: palm when on. Off is a plaster track inside the control edge, so it
/// still shows on a night card (the system's off track was 1.4:1 there). The label is drawn only
/// when asked (`showsLabel`); otherwise it is the switch's spoken name.
struct SwitchStyle: ToggleStyle {
    var showsLabel = false

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        let edge = on ? Palette.palm.edgeShade : Palette.controlEdge
        HStack(spacing: 12) {
            if showsLabel {
                configuration.label
                Spacer(minLength: 8)
            }
            Capsule()
                .fill(on ? Palette.palm : Palette.plaster)
                .overlay(Capsule().strokeBorder(edge, lineWidth: 1.5))
                .frame(width: 52, height: 32)
                .overlay(alignment: on ? .trailing : .leading) {
                    Circle().fill(Color.white)
                        .overlay(Circle().strokeBorder(edge, lineWidth: 1.5))
                        .frame(width: 26, height: 26)
                        .padding(3)
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: on)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// Opens a screen inside the app.
struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
    }
}

/// Opens something outside the app.
struct OutArrow: View {
    var body: some View {
        Image(systemName: "arrow.up.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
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

/// A choice on a page (onboarding's options, the goal): flat on the page, a raised soft-saffron
/// sticker once chosen, the tick at the end.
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
                CheckDot(kind: .chosen, on: selected, square: multi)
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

/// Chosen options are raised soft-saffron stickers; the rest lie flat on the page with a thin line.
/// (Dashes are kept for things still to do.)
struct OptionBackground: ViewModifier {
    let selected: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if selected {
            // Chosen: soft saffron with a saffron outline (at night the outline, not a step, says it).
            content.sticker(padding: 14, fill: Palette.chosen, radius: 18, stroke: Palette.saffron.edgeShade)
        } else {
            content
                .padding(14)
                .background(Palette.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Palette.line, lineWidth: 1.5))
                .padding(.bottom, 3)
        }
    }
}

/// A choice between two or three short options, in the app's own chosen look rather than the
/// stock grey segmented control: the chosen one in soft saffron with a saffron edge, as option cards.
struct Segments<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        HStack(spacing: 8) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                let on = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .font(on ? Typo.captionBold : Typo.caption)
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(on ? Palette.chosen : Palette.card.opacity(0.6), in: shape)
                        .overlay(shape.strokeBorder(on ? Palette.saffron.edgeShade : Palette.line, lineWidth: on ? 2 : 1.5))
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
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
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.stepShade).offset(y: 2))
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
        .buttonStyle(StepButtonStyle(radius: 14, lift: 3, edge: color.stepShade))
    }
}

/// The streak in the Home header: the Najdi star and the days, on saffron. Opens the record.
/// Always with its number: before the first day it's an unlit star and «٠» on a plain tile.
struct StreakTile: View {
    let days: Int
    var action: () -> Void

    var body: some View {
        HeaderTile(color: days == 0 ? Palette.card : Palette.saffron, action: action) {
            HStack(spacing: 7) {
                if days == 0 {
                    StarShape().stroke(Palette.ink3, lineWidth: 2).frame(width: 19, height: 19)
                } else {
                    NajdiStar()
                }
                Text(days == 0 ? 0.ar : Copy.Common.days(days))
                    .font(Typo.display(17))
                    .foregroundStyle(days == 0 ? Palette.ink : Palette.onAccent)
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


/// A flat tile holding an SF Symbol, beside a row's name. Neutral (plaster, ink glyph) unless its
/// colour means something by the app's colour meanings (lilac: Plus): a colour that means nothing
/// is noise. Decoration, so flat: only pressable things are raised (design/PRESSABLE.md).
struct IconTile: View {
    let symbol: String
    var color: Color? = nil
    var size: CGFloat = 46

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(color == nil ? Palette.ink : Palette.onAccent)
            .frame(width: size, height: size)
            .background(shape.fill(color ?? Palette.plaster))
            .overlay(shape.stroke(color?.edgeShade ?? Palette.edge, lineWidth: 2))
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
