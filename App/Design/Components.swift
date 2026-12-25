import SwiftUI

// One look for each job (design/CONSISTENCY.md): screens build from these, and don't restyle them. The buttons, the rows
// and the rest have files of their own beside this one.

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

/// The top of a screen: its title (always `Typo.screenTitle`) at the start, and an optional line under it. On a sheet
/// that is all (its handle closes it); in a flow the way back comes before the title, because it points back. Nothing
/// ever stacks under it.
struct ScreenHeader: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            if let back { BackTile(action: back) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.screenTitle).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(ClosesSheet(offered: back == nil))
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

/// A card as wide as the page: a display (a month, totals, the du'a), or one thing to press. `tint` stains it when that
/// means something (the green of progress, the lock's state).
struct Panel: ViewModifier {
    var padding: CGFloat = Metrics.cardInset
    var tint: Color? = nil
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frosted(radius: Metrics.heroRadius, tint: tint)
    }
}

extension View {
    func panel(padding: CGFloat = Metrics.cardInset, tint: Color? = nil) -> some View { modifier(Panel(padding: padding, tint: tint)) }
}

/// A fact said in words, with no pill around it: the streak under «تقبّل الله», the days before Ramadan. In a pill it
/// read as a second button: saffron is for what you press.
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

/// A choice on a page (the goal): a frosted card; once chosen its frost turns soft saffron, with a bare check at the end.
/// No ring: never a yellow outline on a card.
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
            .padding(14)
            .frosted(radius: Metrics.cardRadius, tint: selected ? Palette.saffronSoft.opacity(0.85) : nil)
            .animation(.easeOut(duration: 0.15), value: selected)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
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

/// The one search box (the mushaf's index, the cities): the glass, what is typed or an example of it, and once there is
/// something, the way to clear it.
struct SearchBox: View {
    let example: String
    @Binding var words: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.placeholder)
                .accessibilityHidden(true)
            // The app's placeholder ink (the system's grey prompt was unmeasured on the white field).
            TextField(text: $words, prompt: Text(example).foregroundStyle(Palette.placeholder)) { Text(example) }
                .accessibilityLabel(example)
                .font(Typo.body)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !words.isEmpty {
                Button { words = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 17))
                        .foregroundStyle(Palette.ink3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -12)
                .accessibilityLabel(Copy.Common.clear)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .frosted(radius: Metrics.cardRadius)
    }
}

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
