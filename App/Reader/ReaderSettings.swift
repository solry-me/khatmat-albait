import SwiftUI
import WirdCore

struct ReaderSettingsSheet: View {
    @Environment(AppModel.self) private var model
    let suras: [Int]
    @State private var history = false
    /// The theme pressed, until the page has turned to it.
    @State private var chosen: AppSettings.ReaderTheme?

    var body: some View {
        @Bindable var model = model
        FittedSheet(about: 530) {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: Copy.Reader.settings).onSheet(over: 20)
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.Reader.fontSize).font(Typo.bodyBold).accessibilityHidden(true)      // the slider says it
                    // «ع» small and large, like the reader's own size button (a bare alef read as «١»).
                    HStack(spacing: 14) {
                        Text("ع").font(Typo.quran(16)).accessibilityHidden(true)
                        Slider(value: $model.look.fontSize, in: 19...36, step: 1)
                            .accessibilityLabel(Copy.Reader.fontSize)
                            .accessibilityValue(Int(model.look.fontSize).ar)
                        Text("ع").font(Typo.quran(30)).accessibilityHidden(true)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.Reader.layout).font(Typo.bodyBold)
                    Segments(options: [(AppSettings.ReaderLayout.verses, Copy.Reader.layoutVerses),
                                       (.pages, Copy.Reader.layoutPages)],
                             selection: $model.look.layout)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.Reader.theme).font(Typo.bodyBold)
                    Segments(options: [(AppSettings.ReaderTheme.auto, Copy.Reader.themeAuto),
                                       (.paper, Copy.Reader.themePaper), (.night, Copy.Reader.themeNight)],
                             selection: Binding(get: { chosen ?? model.look.theme }, set: { chosen = $0 }))
                }
                // What's read leaves the screen: this is where all of it can be put back. In both layouts, so the sheet
                // keeps its height when one is chosen (it jumped under the finger).
                GroupCard {
                    Button { history = true } label: {
                        ListRow(symbol: "arrow.uturn.backward", title: Copy.Reader.readTitle) { Chevron() }
                    }
                    .buttonStyle(.plain)
                }
                Text(Copy.Reader.source).font(Typo.small).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .sheetMargins()
        }
        .task(id: chosen) {
            // Once the switch has slid across, everything turns together.
            guard chosen != nil else { return }
            try? await Task.sleep(for: .milliseconds(260))
            if !Task.isCancelled { turn() }
        }
        .onDisappear(perform: turn)
        .sheet(isPresented: $history) {
            // The page's first sura stood for the one being read, and seventeen suras never begin a page.
            ReadVersesSheet(suras: suras.isEmpty ? [(model.readerVerses(onPage: model.readerPage).first ?? VerseRef(1, 1)).sura] : suras)
                .presentationDetents([.medium, .large])
                .paperSheet()
        }
        .task { if ScreenshotMode.screen == "reader-verses" { history = true } }
    }

    private func turn() {
        guard let theme = chosen else { return }
        chosen = nil
        guard theme != model.look.theme else { return }
        Dissolve.over { model.look.theme = theme }
    }
}

/// The verses already read of the sura open in the reader (a mushaf page can hold several); swipe one, or press
/// its arrow, to put it back.
struct ReadVersesSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// The verse VoiceOver goes on to when a row leaves.
    @AccessibilityFocusState private var heard: VerseRef?
    let suras: [Int]
    /// Its rows begin under the title: the list's own margin is narrower than the page's, and the verses stood outside it.
    private static let rowRoom = EdgeInsets(top: 15, leading: Metrics.gutter, bottom: 15, trailing: Metrics.gutter)

    var body: some View {
        let quran = model.quran
        let sections = suras.map { ReaderSection($0, model: model) }
        let any = sections.contains { !$0.read.isEmpty }
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: Copy.Reader.readTitle, subtitle: any && !typeSize.isAccessibilitySize ? Copy.Reader.readHint : nil)
                .onSheet(over: Self.rowRoom.top)
                .padding(.horizontal, Metrics.gutter)
            List {
                if !any {
                    NoteLine(text: Copy.Reader.readEmpty, color: Palette.inkSoft)
                        .frame(maxWidth: .infinity)
                        .transition(.inTurn)
                        .listRowInsets(Self.rowRoom)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else if typeSize.isAccessibilitySize {
                    // Scroll the summary with the verses so it can't crowd out the undo actions.
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(sections, id: \.sura) { section in
                            Text(section.summary).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        }
                        Text(Copy.Reader.readHint).font(Typo.caption).foregroundStyle(Palette.inkSoft)
                    }
                    .listRowInsets(Self.rowRoom)
                    .listRowBackground(Color.clear)
                }
                ForEach(sections, id: \.sura) { section in
                    // One sura needs no name over it: it is the one being read.
                    if sections.count > 1, !section.read.isEmpty {
                        Text(Copy.Reader.sura(quran.sura(section.sura).name)).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                            .listRowInsets(Self.rowRoom)
                            .listRowBackground(Color.clear)
                            .accessibilityAddTraits(.isHeader)
                    }
                    ForEach(section.read, id: \.self) { ref in
                        row(ref)
                            .listRowInsets(Self.rowRoom)
                            .listRowBackground(Color.clear)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) { undo(ref) }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) { undo(ref) }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .speaks(any ? nil : Copy.Reader.readEmpty)
    }

    private func row(_ ref: VerseRef) -> some View {
        let words = model.quran.displayParts(ref).body
        return HStack(spacing: 12) {
            Text(words)
                .font(Typo.quran(20))
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text(verbatim: Copy.Reader.spokenVerse(ref.aya, words)))
                .accessibilityFocused($heard, equals: ref)
            // The mushaf's own marker, as at the end of the verse on its card.
            Text(verbatim: "\u{06DD}" + ref.aya.ar)
                .font(Typo.quran(22))
                .foregroundStyle(Color(scheme == .dark ? Palette.markerNight : Palette.markerPaper))
                .fixedSize()
                .accessibilityHidden(true)      // said with its verse
            // Not every hand can swipe, and a verse read before the mushaf was opened has no other way back.
            Button { takeBack(ref) } label: {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 15, weight: .semibold))
            }
            .buttonStyle(QuietButtonStyle(color: Palette.ink2))
            .disabled(model.readerPartChange != nil)
            .opacity(model.readerPartChange == nil ? 1 : 0.45)
            .padding(.trailing, -12)        // its glyph on the margin, not its 44 pt
            .accessibilityLabel(Copy.Reader.unmarkAya(ref.aya))
        }
    }

    private func takeBack(_ ref: VerseRef) {
        let rest = suras.flatMap { ReaderSection($0, model: model).read }.filter { $0 != ref }
        let next = rest.first { $0 > ref } ?? rest.last
        withAnimation { model.toggleVerse(ref) }
        VoiceOver.later { heard = next }
    }

    private func undo(_ ref: VerseRef) -> some View {
        Button { takeBack(ref) } label: {
            Label(Copy.Reader.unmarkVerse, systemImage: "arrow.uturn.backward")
        }
        .tint(Color(hex: 0x8A8478))
        // A family part that has moved on keeps its marks as they were.
        .disabled(model.readerPartChange != nil)
    }
}
