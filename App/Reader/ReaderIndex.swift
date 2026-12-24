import SwiftUI
import WirdCore

/// The index, for both ways of reading: the suras or the juz, and a search that takes a name or a
/// number («الكهف», «٢٩٣»). Within a family part only that part's suras are listed.
struct ReaderIndexSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Where the reader is now.
    let sura: Int
    let page: Int
    var pick: (QuranSearch.Hit) -> Void

    private enum Tab { case suras, parts }
    @State private var tab: Tab = .suras
    @State private var query = ""

    var body: some View {
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let hits = searching
            ? QuranSearch.hits(query, in: model.quran, suras: model.readerSuras, pages: model.readerPages)
            : (tab == .suras ? model.readerSuras.map(QuranSearch.Hit.sura) : (1...Quran.juzCount).map(QuranSearch.Hit.juz))
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: Copy.Reader.suraIndex)
                .padding(.horizontal, 22).padding(.top, 22)
            search.padding(.horizontal, 22).padding(.top, 14)
            // One juz is open when reading for the family: nothing to choose between.
            if !searching && model.readerPart == nil {
                Segments(options: [(Tab.suras, Copy.Reader.indexSuras), (.parts, Copy.Reader.indexParts)], selection: $tab)
                    .padding(.horizontal, 22).padding(.top, 12)
            }
            if hits.isEmpty {
                NoteLine(text: Copy.Reader.indexNothing, color: Palette.inkSoft)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 22).padding(.top, 32)
                Spacer(minLength: 0)
            } else {
                ScrollViewReader { proxy in
                    List(hits, id: \.self) { hit in
                        Button {
                            pick(hit)
                            dismiss()
                        } label: { row(hit) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isCurrent(hit) ? .isSelected : [])
                        .listRowBackground(Color.clear)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .scrollDismissesKeyboard(.immediately)
                    // Opens where you are, not at al-Fatiha: the one before yours at the top, so the
                    // current one sits second and no half-cut row hangs under the title (r67).
                    .onAppear { if !searching { showCurrent(proxy) } }
                }
                // A new list for the search and for each tab, so each opens at its own place.
                .id(searching ? 2 : (tab == .suras ? 0 : 1))
                .padding(.top, 8)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .speaks(hits.isEmpty ? Copy.Reader.indexNothing : nil)
        .task { if ScreenshotMode.screen == "reader-index-juz" { tab = .parts } }
        .task { if ScreenshotMode.screen == "reader-index-search" { query = "٣٠" } }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.placeholder)
                .accessibilityHidden(true)
            TextField(text: $query, prompt: Text(Copy.Reader.indexSearch).foregroundStyle(Palette.placeholder)) {
                Text(Copy.Reader.indexSearch)
            }
            .accessibilityLabel(Copy.Reader.indexSearch)
            .font(Typo.body)
            .autocorrectionDisabled()
            .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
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
        .frosted(radius: 24)
    }

    private func isCurrent(_ hit: QuranSearch.Hit) -> Bool {
        switch hit {
        case .sura(let s): return s == sura
        case .juz(let j): return j == model.quran.juz(ofPage: page)
        case .page(let p): return p == page
        }
    }

    private func showCurrent(_ proxy: ScrollViewProxy) {
        switch tab {
        case .suras: proxy.scrollTo(QuranSearch.Hit.sura(max(model.readerSuras.lowerBound, sura - 1)), anchor: .top)
        case .parts: proxy.scrollTo(QuranSearch.Hit.juz(max(1, model.quran.juz(ofPage: page) - 1)), anchor: .top)
        }
    }

    @ViewBuilder private func row(_ hit: QuranSearch.Hit) -> some View {
        switch hit {
        case .sura(let s):
            let section = ReaderSection(s, model: model)
            let read = section.read.count
            // One line under the name: the sura's length, or how far you are once started.
            IndexRow(number: s, title: Copy.Reader.sura(model.quran.sura(s).name),
                     detail: read > 0 && read < section.total ? section.summary : Copy.Reader.ayas(section.total),
                     current: isCurrent(hit), done: read == section.total ? section.doneText : nil)
        case .juz(let j):
            let first = model.quran.firstVerse(ofJuz: j)
            let done = model.quran.pages(inJuz: j).allSatisfy { page in
                model.quran.verses(onPage: page).allSatisfy { model.quran.juz(of: $0) != j || model.readVerses.contains($0) }
            }
            IndexRow(number: j, title: Copy.Reader.juz(j),
                     detail: Copy.Reader.juzOpens(model.quran.sura(first.sura).name, page: model.quran.page(of: first)),
                     current: isCurrent(hit), done: done ? Copy.Reader.partDone : nil)
        case .page(let p):
            IndexRow(number: nil, title: Copy.Reader.page(p),
                     detail: Copy.Reader.sura(model.quran.headerSura(ofPage: p).name), current: isCurrent(hit), done: nil)
        }
    }
}

/// One place in the index: its number in a disc (saffron only where you are), its name, a line
/// under it, and iOS's bare check once it's read.
private struct IndexRow: View {
    let number: Int?
    let title: String
    let detail: String
    let current: Bool
    /// What VoiceOver says of a finished row; nil while it isn't.
    let done: String?
    /// iOS's Differentiate Without Colour: a ring as well as the saffron says which disc is where you are.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let number {
                    Text(number.ar).font(Typo.display(12))
                        .lineLimit(1).minimumScaleFactor(0.5)      // a fixed 34 pt disc
                } else {
                    Image(systemName: "book.pages").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
                }
            }
            .foregroundStyle(current ? Palette.onAccent : Palette.ink)
            .frame(width: 34, height: 34)
            .background(Circle().fill(current ? Palette.saffron : Palette.well))
            .overlay { if current && withoutColour { Circle().strokeBorder(Palette.onAccent, lineWidth: 2) } }
            // «الجزء ٥» has said its number.
            .accessibilityHidden(number.map { title.hasSuffix(" \($0.ar)") } ?? true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                Text(detail).font(Typo.small).foregroundStyle(Palette.ink2)
            }
            Spacer()
            if done != nil { ListCheck(kind: .done) }
            Chevron()
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ?? "")
    }
}
