import SwiftUI

/// A group of rows on a page (settings, a sheet): a frosted card with an optional title and a line under
/// it. The rows go inside, with `RowDivider` between them.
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
        .padding(title == nil ? 12 : 18)
        .frosted(radius: Metrics.heroRadius)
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

/// The line between rows: a hairline, as in Apple's lists.
struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.well)
            .frame(height: 1)
    }
}

/// Every switch in the app: Apple's own (it turns to glass while you drag it), palm when on. Its label is only spoken.
struct SwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { configuration.label }
            .toggleStyle(.switch)
            .labelsHidden()
            .tint(Palette.palm)
            .sensoryFeedback(.selection, trigger: configuration.isOn)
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
