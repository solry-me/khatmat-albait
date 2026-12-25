import SwiftUI
import UIKit
import WirdCore

// MARK: Cards

/// A card: frosted glass over the sky backdrop (GLASS.md), rounded concentric with the screen, a
/// bright rim along its top. No ink outline and no step: those said "sticker" and "press me".
struct StickerCard: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = Metrics.cardRadius

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frosted(radius: radius)
    }
}

extension View {
    func sticker(padding: CGFloat = 16, radius: CGFloat = Metrics.cardRadius) -> some View {
        modifier(StickerCard(padding: padding, radius: radius))
    }
}

extension View {
    /// Keep compact screens and sheets in place when they fit. With larger text, make the
    /// entire stack reachable instead of compressing it into the fixed presentation height.
    func scrollIfTooTall() -> some View {
        ViewThatFits(in: .vertical) {
            self
            // Out to the page's edges and back in, so the scroll view doesn't cut the soft shadows of
            // what's in it into hard lines.
            ScrollView { self.padding(.horizontal, Metrics.gutter) }
                .padding(.horizontal, -Metrics.gutter)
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

/// A second action beside the main one: sand-stained Liquid Glass (`Palette.control`) with ink words.
/// Clear glass couldn't be seen on a white card or on the page.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 54
    /// False for a small pill that hugs its words (Home's way into the last ten nights).
    var fullWidth = true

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
            .glassSurface(in: Capsule(), tint: Palette.control)
            .modifier(PressGive(pressed: configuration.isPressed))
    }
}

/// A choice among a few (pause length, which prayers): sand glass capsules, the chosen one stained saffron. Put a row of them in a `GlassGroup` so
/// the stain slides between them.
struct ChoiceChipStyle: ButtonStyle {
    var on: Bool
    var height: CGFloat = 44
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
            .glassSurface(in: Capsule(), tint: on ? Palette.saffron : Palette.control)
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

extension View {
    /// For a page or a button that changes in place: for a moment after `value` does, it answers no touch. What comes
    /// stands where the finger still is, and the second tap of a double press on «بدء الوقفة» was «أنهيتُ صلاتي».
    func settlesFirst(_ value: some Equatable, for milliseconds: Int = 500) -> some View {
        modifier(SettlesFirst(value: value, milliseconds: milliseconds))
    }
}

private struct SettlesFirst<Value: Equatable>: ViewModifier {
    let value: Value
    let milliseconds: Int
    @State private var settling = false

    func body(content: Content) -> some View {
        content
            // Something over it, there only for that moment: `allowsHitTesting(true)` made iOS 27 say that nothing
            // under it can be touched (24 Dec 2026).
            .overlay {
                if settling { Color.clear.contentShape(Rectangle()).onTapGesture {}.accessibilityHidden(true) }
            }
            .onChange(of: value) { settling = true }
            .task(id: settling) {
                guard settling else { return }
                try? await Task.sleep(for: .milliseconds(milliseconds))
                if !Task.isCancelled { settling = false }
            }
    }
}

// MARK: One thing in another's place

extension AnyTransition {
    /// One after the other in the same place, never both at once: what goes is gone before what comes is there. (They
    /// lay half transparent over each other; owner, 25 Dec 2026: "you can see the bad parts clearly if you look at it
    /// frame by frame".)
    static var inTurn: AnyTransition { inTurn(after: 0.16) }

    /// The same, coming later: something else has to be out of the way first.
    static func inTurn(after wait: Double) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.24).delay(wait)), removal: .opacity.animation(.easeIn(duration: 0.12)))
    }
}

extension Animation {
    /// What closes up behind something that goes `inTurn` waits until it has gone, and never slides over it.
    var onceGone: Animation { delay(0.12) }
}

extension View {
    /// Words that change where they stand: the old ones go, then the new ones come. Left to itself, iOS fades the one
    /// through the other whenever the change is part of a movement. (`contentTransition(.identity)` where they answer
    /// every press: there they change at once.)
    func takesTurns(_ words: some Hashable, at alignment: Alignment = .center) -> some View {
        ZStack(alignment: alignment) { self.id(words).transition(.inTurn) }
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

    private var hasTile: Bool {
        if case .back = tile { return true }
        return false
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            if case let .back(action) = tile {
                BackTile(action: action)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.screenTitle).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(ClosesSheet(offered: !hasTile))
                    .takesTurns(title, at: .leading)
                if let subtitle {
                    // Ink, a little softened: grey ink2 sinks into a coloured sky.
                    Text(subtitle).font(Typo.ui(14, .medium)).foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .takesTurns(subtitle, at: .leading)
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
/// palm (a sura read, a member's reading), `.chosen` is ink (the city, an
/// option, a plan, what Plus includes): you see it by brightness, not colour. Tiles never carry it: a tile fills when done
/// (`DeedTile`), a prayer's sky lights up (`PrayerStep`), a face's ring closes (`FaceRing`).
struct ListCheck: View {
    enum Kind { case done, chosen }
    var kind: Kind = .done
    var size: CGFloat = 16

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(kind == .done ? Palette.palmDeep : Palette.ink)
            .accessibilityHidden(true)
    }
}

/// A Hijri month as a calendar: seven days a row from Sunday, as calendars in Saudi Arabia run, so
/// a day is found by its weekday. A day whose reading was completed is lit in pale gold, the light of
/// Last Ten's kept nights, and days in a row join into one band. Nothing else is filled, so only lit
/// days draw the eye and the month needs no legend. (It was a grid of six solid saffron squares, which looked like twenty
/// buttons and lined up with no week.)
struct MonthGrid: View {
    enum Mark { case done, quiet, paused }
    struct Day {
        let number: Int
        var mark: Mark = .quiet
        var today = false
        var later = false
        /// Today's reading so far, 0 to 1; nil on a day with no pages set (its ring is whole).
        var progress: Double?
        var label = ""
        var value = ""
    }

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @ScaledMetric(relativeTo: .title) private var disc: CGFloat = 40
    /// The first day's weekday, 0 for Sunday.
    let firstWeekday: Int
    let days: [Day]

    /// The light itself, by day and at night, and the ink on it. Its pale gold is 1.4:1 on the white card, 3:1
    /// with Increase Contrast.
    static let lit = Color(light: 0xF5D793, dark: 0xF0D08C, firmLight: 0xBF8A1E, firmDark: 0xF0D08C)
    /// A day still to come: a step fainter than a past day's `ink2`, over 3:1 on the card.
    static let laterInk = Color(light: 0x72695F, dark: 0xA3A19C)

    var body: some View {
        let side = min(disc, 46)        // seven across: larger text shrinks to its disc instead
        // Whole weeks, each a row of seven, laid out by hand. A lazy grid took the weekday heads and
        // days 1 to 6 for the same cells (both counted from small numbers) and dropped a week.
        let cells: [Day?] = Array(repeating: nil, count: firstWeekday) + days
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(Copy.Record.weekdays, id: \.self) { letter in
                    Text(letter)
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)
            .accessibilityHidden(true)
            ForEach(Array(stride(from: 0, to: cells.count, by: 7)), id: \.self) { start in
                HStack(spacing: 0) {
                    ForEach(start..<(start + 7), id: \.self) { i in
                        if i < cells.count, let day = cells[i] {
                            cell(day, side: side)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(day.label)
                                .accessibilityValue(day.value)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: side).accessibilityHidden(true)
                        }
                    }
                }
                .background { bands(cells, from: start, side: side) }
            }
        }
    }

    /// Days read in a row are one band of light, drawn behind the week: a run is seen as a run, and
    /// a missed day as the gap in it. (Eleven separate discs said nothing about each other.)
    private func bands(_ cells: [Day?], from start: Int, side: CGFloat) -> some View {
        var runs: [ClosedRange<Int>] = []
        for i in start..<min(start + 7, cells.count) where cells[i]?.mark == .done {
            if let last = runs.last, last.upperBound == i - start - 1 {
                runs[runs.count - 1] = last.lowerBound...(i - start)
            } else {
                runs.append((i - start)...(i - start))
            }
        }
        return GeometryReader { g in
            let column = g.size.width / 7
            ForEach(runs, id: \.lowerBound) { run in
                Capsule().fill(Self.lit)
                    .frame(width: column * CGFloat(run.count - 1) + side, height: side)
                    // Sunday is the rightmost column.
                    .position(x: g.size.width - column * (CGFloat(run.lowerBound + run.upperBound) / 2 + 0.5),
                              y: g.size.height / 2)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func cell(_ day: Day, side: CGFloat) -> some View {
        let done = day.mark == .done
        return Text(day.number.ar)
            .font(Typo.display(16))
            .lineLimit(1).minimumScaleFactor(0.5)
            .padding(.top, 3)       // Baloo sits high in its line box
            .foregroundStyle(done ? Palette.onAccent : (day.today ? Palette.ink : (day.later ? Self.laterInk : Palette.ink2)))
            .frame(width: side, height: side)
            .background { if day.mark == .paused { Circle().fill(Palette.well) } }
            // Today stands apart, even once it's lit, in a neutral ring, never a yellow one (owner, 18
            // Dec 2026). Until then the ring fills with today's pages, as the family's rings do.
            .overlay {
                if day.today {
                    let part = done ? 1 : day.progress.map { min($0, 0.95) } ?? 1
                    ZStack {
                        Circle().stroke(Palette.ink.opacity(part < 1 ? 0.18 : 0), lineWidth: 3)
                        Circle().trim(from: 0, to: part)
                            .stroke(done ? Palette.onAccent : Palette.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .padding(1.5)
                }
            }
            // Without colour, a lit day also carries a check and a rest a pause mark.
            .overlay(alignment: .bottom) {
                if differentiate && day.mark != .quiet {
                    Image(systemName: done ? "checkmark" : "pause.fill")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(done ? Palette.onAccent : Palette.ink)
                        .padding(.bottom, 3)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity)
    }
}

/// A group of rows on a page (settings, a sheet): a frosted card with an optional title and a line under
/// it. The rows go inside, with `DashedDivider` between them.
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
        .sticker(padding: title == nil ? 12 : 18, radius: Metrics.heroRadius)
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
    /// For a row whose control has the row's own name (a switch, a menu, «إزالة نورة من البيت»): VoiceOver hears
    /// the name once, from the control, with the line under it as its hint.
    var controlSpeaks = false
    @ViewBuilder var icon: () -> Icon
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    init(title: String, subtitle: String? = nil, titleColor: Color = Palette.ink, stacksAtLargeText: Bool = false,
         controlSpeaks: Bool = false, @ViewBuilder icon: @escaping () -> Icon, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title; self.subtitle = subtitle; self.titleColor = titleColor
        self.stacksAtLargeText = stacksAtLargeText; self.controlSpeaks = controlSpeaks; self.icon = icon; self.trailing = trailing
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Typo.bodyBold).foregroundStyle(titleColor)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityHidden(controlSpeaks)
    }

    @ViewBuilder private var control: some View {
        // Only where there is one: an empty hint still wraps the control in an element of its own.
        if controlSpeaks, let subtitle, !subtitle.isEmpty { trailing().accessibilityHint(subtitle) } else { trailing() }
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
                    control
                }
            } else {
                HStack(spacing: 12) {
                    icon()
                    labels
                    Spacer(minLength: 8)
                    control
                }
            }
        }
        .padding(.vertical, 10)
        // A name alone, with no icon (a city), came to 42 pt.
        .frame(minHeight: 44)
        .modifier(RowTouch(whole: !controlSpeaks))
    }
}

/// The whole of a row answers when the row itself is what is pressed. Where its control is (a switch, a menu), only
/// that: iOS would give a menu the whole row's frame, and VoiceOver's press in the middle land on nothing (24 Dec 2026).
private struct RowTouch: ViewModifier {
    let whole: Bool
    func body(content: Content) -> some View {
        if whole { content.contentShape(Rectangle()) } else { content.accessibilityElement(children: .contain) }
    }
}

extension ListRow where Icon == IconTile {
    init(symbol: String, color: Color? = nil, title: String, subtitle: String? = nil, stacksAtLargeText: Bool = false,
         controlSpeaks: Bool = false, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, subtitle: subtitle, stacksAtLargeText: stacksAtLargeText, controlSpeaks: controlSpeaks,
                  icon: { IconTile(symbol: symbol, color: color, size: 40) }, trailing: trailing)
    }
}

/// A row that does its thing right where it is, with nothing to open: restoring purchases, a new
/// family code, deleting your data, leaving the house. In ink with no end mark these read as
/// labels, like the version row (r51). So, as in iOS's own lists, an action has no chevron and
/// its glyph and name take an action's colour instead of ink: the deep amber for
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
        let color = role == .destructive ? Palette.redInk : Palette.amber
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
func plusNamed(_ string: String, plus colour: Color = Palette.lilacInk) -> Text {
    var line = AttributedString(string)
    if let plus = line.range(of: Copy.Paywall.plusShort) {
        line[plus].swiftUI.foregroundColor = colour
    }
    return Text(line)
}

/// The line between rows: a hairline, as in Apple's lists. (It was dashed once; only the name still is.)
struct DashedDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.well)
            .frame(height: 1)
    }
}

/// Every switch in the app: Apple's own (it turns to glass while you drag it), palm when on.
/// The label is drawn only when asked (`showsLabel`); otherwise it is the switch's spoken name.
struct SwitchStyle: ToggleStyle {
    var showsLabel = false

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            if showsLabel {
                configuration.label
                Spacer(minLength: 8)
            }
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(Palette.palm)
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

/// A choice on a page (the goal): a frosted card; once chosen its frost turns soft saffron, with the
/// check at the end (`OptionBackground`).
struct OptionCard: View {
    let title: String
    var detail: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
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
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // iOS's own switch keeps its small words whatever the text size.
                VStack(spacing: 8) {
                    ForEach(options.indices, id: \.self) { i in
                        OptionCard(title: options[i].title, selected: options[i].value == selection) { selection = options[i].value }
                    }
                }
            } else {
                Picker("", selection: $selection) {
                    ForEach(options.indices, id: \.self) { i in
                        Text(options[i].title).tag(options[i].value)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: Small pieces

struct SectionHeader: View {
    let title: String
    var trailing: String?
    /// What pressing the trailing line opens, for VoiceOver.
    var hint = ""
    /// Opens what the trailing line is about; it then ends in the chevron.
    var action: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            // One under the other where they don't fit: side by side each broke, a word to a line.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    name.fixedSize()
                    Spacer(minLength: 16)
                    line.fixedSize()
                }
                VStack(alignment: .leading, spacing: 4) {
                    name
                    line
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            HStack(alignment: .firstTextBaseline) {
                name
                Spacer()
                line
            }
        }
    }

    private var name: some View {
        Text(title).font(Typo.display(17)).foregroundStyle(Palette.ink)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var line: some View {
        if let trailing {
            let words = Text(trailing).font(Typo.caption).foregroundStyle(Palette.ink2)
            if let action {
                Button(action: action) {
                    HStack(spacing: 6) {
                        words
                        Chevron()
                    }
                    // A full-height target that takes no more room than the line did.
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(hint)
                .padding(.vertical, typeSize.isAccessibilitySize ? 0 : -14)
            } else {
                words
            }
        }
    }
}

/// A line and the small button that answers it («موعد الختمة الآن ٧ شوّال», «تراجُع»). At accessibility text sizes the
/// button stands under the line: beside it the words broke one to a line.
struct LineWithButton<Line: View, Answer: View>: View {
    @ViewBuilder let line: Line
    @ViewBuilder let button: Answer
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                line
                button
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 12) {
                line
                Spacer(minLength: 8)
                button
            }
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

/// A prayer as a row, for Home's prayers at accessibility sizes. The sky stays beside the words when
/// the page count needs its own line.
struct PrayerAllocationRow: View {
    let slot: PrayerSlot
    let title: String
    let pages: Int
    var lit = true
    var titleColor: Color = Palette.ink

    private var labels: some View { Text(title).font(Typo.bodyBold).foregroundStyle(titleColor) }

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

/// A person's face: the painted one they chose. Until they choose, the first letter of their name, and
/// with no name either, iOS's plain figure. The app never picks a face for someone: it can't know if
/// they are a man, a woman or a child (owner, 23 Dec 2026).
struct Avatar: View {
    let name: String
    var kind: AvatarKind? = nil
    var size: CGFloat = 34
    var ring: Color? = Palette.card

    var body: some View {
        Group {
            if let kind {
                Image(kind.asset).resizable().scaledToFill()
            } else if let letter = name.first {
                // Sized by its disc, not by the text size.
                Text(String(letter)).font(.custom("BalooBhaijaan2-ExtraBold", fixedSize: size * 0.46))
                    .foregroundStyle(Palette.ink)
                    .padding(.top, size * 0.06)       // Baloo sits high in its line box
                    .frame(width: size, height: size)
                    .background(Palette.well)
            } else {
                Image(systemName: "person.fill").font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: size, height: size)
                    .background(Palette.well)
            }
        }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .padding(ring == nil ? 0 : 2.5)
            .background { if let ring { Circle().fill(ring) } }
            // Every face appears beside its name (or inside an element that says it), so VoiceOver
            // skips the picture rather than read the name twice.
            .accessibilityHidden(true)
    }
}

extension Avatar {
    /// A relative's face, as they chose it.
    init(_ member: CircleMember, size: CGFloat) {
        self.init(name: member.name, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: size, ring: nil)
    }
}

/// A control in a screen's top corner: clear Liquid Glass floating over the picture, its glyph or
/// count in ink.
struct HeaderTile<Content: View>: View {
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
    /// Tonight would end it: the star sinks and comes back like a lamp running low.
    var fading = false
    var action: () -> Void

    var body: some View {
        HeaderTile(action: action) {
            HStack(spacing: 7) {
                if days == 0 {
                    StarShape().stroke(Palette.ink3, lineWidth: 2).frame(width: 19, height: 19)
                } else {
                    NajdiStar().modifier(Fading(on: fading))
                }
                // «٠» alone is a dot: with no days yet it is named for what it opens.
                Text(days == 0 ? Copy.Record.title : Copy.Common.days(days))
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

// MARK: VoiceOver

/// What VoiceOver is told when the screen changes away from its focus. Nothing here shows, and nothing runs
/// while VoiceOver is off: no one else's page may move for it.
@MainActor
enum VoiceOver {
    /// A line that has just appeared, said aloud. A moment late: said at once, the pressed button's own answer
    /// talks over it.
    /// `first`: said to its end before anything the focus moves to (today's reading done, as the next verse
    /// comes forward).
    static func say(_ words: String?, first: Bool = false) {
        guard let words, !words.isEmpty else { return }
        let line = first ? NSAttributedString(string: words, attributes: [
            .accessibilitySpeechAnnouncementPriority: UIAccessibilityPriority.high.rawValue]) : NSAttributedString(string: words)
        later(0.3) { UIAccessibility.post(notification: .announcement, argument: line) }
    }

    /// Whoever goes from one thing to the next, by ear or with a switch, needs it to be where it was, and for longer.
    static var orSwitchControl: Bool { UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning }

    /// How long an undo that leaves by itself stays.
    static var undoStays: TimeInterval { orSwitchControl ? 60 : 10 }

    /// Another page has taken this one's place without a sheet: VoiceOver starts again at its top.
    static func screenChanged() {
        later { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }

    /// Moves the focus once a list or a step has settled: sent to something still on its way in, it is lost.
    static func later(_ seconds: Double = 0.6, _ move: @escaping () -> Void) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            move()
        }
    }
}

extension View {
    /// Says a message when it changes (an error, «نُسخ الرمز»): it appears somewhere else than under the button
    /// that was pressed, and to someone who can't see it the press did nothing.
    func speaks(_ message: String?) -> some View {
        onChange(of: message) { _, words in VoiceOver.say(words) }
    }

    /// VoiceOver's own way back, a Z drawn with two fingers: the same as the page's back button.
    func goesBack(_ back: @escaping () -> Void) -> some View {
        accessibilityElement(children: .contain).accessibilityAction(.escape, back)
    }
}

/// A sheet closes with its handle and has no ✕, so nothing in it was called «إغلاق»: its title offers that as an
/// action, for VoiceOver and Switch Control. Nothing shows. On a page that isn't a sheet, or while a sheet is
/// busy, there is no action.
struct ClosesSheet: ViewModifier {
    var offered = true
    @Environment(\.isPresented) private var isPresented
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content.accessibilityActions {
            if offered && isPresented && isEnabled {
                Button(Copy.Common.close) { dismiss() }
            }
        }
    }
}

// MARK: Icons

/// The app's icon as iOS shows it beside a name.
struct AppIconTile: View {
    let size: CGFloat

    var body: some View {
        Image("AppIconPreview").resizable().scaledToFill()
            .frame(width: size, height: size)
            .background(Palette.night)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.235, style: .continuous))
            .accessibilityHidden(true)      // VoiceOver read the asset's name
    }
}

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
