import SwiftUI
import WirdCore

/// The index, for both ways of reading: the suras or the thirty parts, and a search that takes a name or a
/// number («الكهف», «٢٩٣»). Within a family part only that part's suras are listed.
///
/// It shows how far the khatmah has come: a sura's card fills from its right edge as it is read, and the parts are one
/// page of thirty tiles, each filling from its foot (owner, 25 Dec 2026, of a plain list with lines between its rows:
/// "it looks quite bland it should show progress in a aesthetic mannar").
struct ReaderIndexSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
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
        let read = partsRead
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
            } else if !searching, tab == .parts, !typeSize.isAccessibilitySize {
                parts(read)
            } else {
                ScrollViewReader { proxy in
                    List(hits, id: \.self) { hit in
                        Button { choose(hit) } label: { row(hit, read) }
                            .buttonStyle(FlatPressStyle())
                            .accessibilityAddTraits(isCurrent(hit) ? .isSelected : [])
                            .listRowInsets(EdgeInsets(top: 5, leading: 22, bottom: 5, trailing: 22))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .scrollDismissesKeyboard(.immediately)
                    .contentMargins(.top, 10, for: .scrollContent)
                    // Out of sight softly under the switch, not cut off by it.
                    // No deeper than the room over a card, so the first one keeps its edge.
                    .mask {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 5)
                            Color.black
                        }
                        .ignoresSafeArea(edges: .bottom)
                    }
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
        .task { if ScreenshotMode.screen?.contains("-index-juz") == true { tab = .parts } }
        .task { if ScreenshotMode.screen == "reader-index-search" { query = "٣٠" } }
    }

    private func choose(_ hit: QuranSearch.Hit) {
        pick(hit)
        dismiss()
    }

    /// The thirty parts at once, five to a row, as tall as the sheet has room for.
    private func parts(_ read: [Int: Int]) -> some View {
        GeometryReader { geo in
            let gap: CGFloat = 9
            let tall = min(104, max(66, (geo.size.height - 16 - 24 - gap * 5) / 6))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: 5), spacing: gap) {
                    ForEach(1...Quran.juzCount, id: \.self) { juz in
                        let total = model.quran.verseCount(inJuz: juz), done = read[juz, default: 0], here = isCurrent(.juz(juz))
                        Button { choose(.juz(juz)) } label: {
                            PartTile(number: juz, share: Double(done) / Double(total), here: here).frame(height: tall)
                        }
                        .buttonStyle(FlatPressStyle())
                        .accessibilityLabel("\(Copy.Reader.juz(juz))، \(opening(of: juz))")
                        .accessibilityValue(done == total ? Copy.Reader.partDone : done > 0 ? Copy.Reader.suraProgress(done, total) : "")
                        .accessibilityAddTraits(here ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 16).padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// How many verses of each part are read.
    private var partsRead: [Int: Int] {
        model.readerMarks.reduce(into: [:]) { $0[model.quran.juz(of: $1), default: 0] += 1 }
    }

    private func opening(of juz: Int) -> String {
        let first = model.quran.firstVerse(ofJuz: juz)
        return Copy.Reader.juzOpens(model.quran.sura(first.sura).name, page: model.quran.page(of: first))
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

    @ViewBuilder private func row(_ hit: QuranSearch.Hit, _ read: [Int: Int]) -> some View {
        switch hit {
        case .sura(let s):
            let section = ReaderSection(s, model: model), done = section.read.count
            // One line under the name: the sura's length, or how far you are once started.
            IndexRow(number: s, title: Copy.Reader.sura(model.quran.sura(s).name),
                     detail: done > 0 && done < section.total ? section.summary : Copy.Reader.ayas(section.total),
                     share: Double(done) / Double(max(1, section.total)), here: isCurrent(hit), done: done == section.total ? section.doneText : nil)
        case .juz(let j):
            let total = model.quran.verseCount(inJuz: j), done = read[j, default: 0]
            IndexRow(number: j, title: Copy.Reader.juz(j), detail: opening(of: j), share: Double(done) / Double(total),
                     here: isCurrent(hit), done: done == total ? Copy.Reader.partDone : nil)
        case .page(let p):
            IndexRow(number: nil, title: Copy.Reader.page(p), detail: Copy.Reader.sura(model.quran.headerSura(ofPage: p).name),
                     share: 0, here: isCurrent(hit), done: nil)
        }
    }
}

/// One place in the index, on a card that fills from its right edge as far as it is read: its number in the mushaf's
/// own marker, its name, a line under it, and iOS's bare check once all of it is.
private struct IndexRow: View {
    let number: Int?
    let title: String
    let detail: String
    /// How much of it is read, 0 to 1.
    let share: Double
    let here: Bool
    /// What VoiceOver says of a finished row; nil while it isn't.
    let done: String?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let number {
                    // A fixed size, as the marker's ring is.
                    Text(verbatim: "\u{06DD}" + number.ar).font(.custom("AmiriQuran-Regular", fixedSize: 27))
                        .foregroundStyle(here ? Palette.amber : Color(UIColor { $0.userInterfaceStyle == .dark ? Palette.markerNight : Palette.markerPaper }))
                        .fixedSize()
                        .offset(y: -11)      // the face leaves more room over it than under
                } else {
                    Image(systemName: "book.pages").font(.system(size: 17, weight: .semibold)).foregroundStyle(Palette.ink)
                }
            }
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Typo.display(19)).foregroundStyle(Palette.ink)
                Text(detail).font(Typo.small).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 8)
            if here { Text(Copy.Reader.youAreHere).font(Typo.smallBold).foregroundStyle(Palette.ink) }
            if done != nil { ListCheck(kind: .done) } else if !here { Chevron() }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .frame(minHeight: 66)
        .background { ReadFill(share: share, from: .leading) }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .frosted(radius: 22)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ?? "")
    }
}

/// One of the thirty parts, filling from its foot as it is read.
private struct PartTile: View {
    let number: Int
    let share: Double
    let here: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(number.ar).font(Typo.display(27)).foregroundStyle(Palette.ink)
            // Its room is kept, so every number stands on one line.
            Group {
                if share >= 1 { ListCheck(kind: .done, size: 13) } else {
                    Text(here ? Copy.Reader.youAreHere : " ").font(Typo.ui(12, .bold)).foregroundStyle(Palette.ink)
                }
            }
            .frame(height: 16)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ReadFill(share: share, from: .bottom) }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .frosted(radius: 20)
        .contentShape(Rectangle())
    }
}

/// How much of something is read, as light coming over its card from one edge: soft where it stops, whole when all of
/// it is.
private struct ReadFill: View {
    let share: Double
    let from: Alignment

    var body: some View {
        if share > 0 {
            GeometryReader { geo in
                let across = from == .leading, whole = share >= 1
                // A verse of al-Baqara shows too.
                let length = (across ? geo.size.width : geo.size.height), reach = whole ? length : min(length, max(18, length * share) + 14)
                LinearGradient(stops: [.init(color: Palette.palmFill, location: 0), .init(color: Palette.palmFill, location: whole ? 1 : max(0, (reach - 28) / reach)),
                                       .init(color: Palette.palmFill.opacity(whole ? 1 : 0), location: 1)],
                               // A gradient's leading is the left, whichever way the words run.
                               startPoint: across ? .trailing : .bottom, endPoint: across ? .leading : .top)
                    .frame(width: across ? reach : nil, height: across ? nil : reach)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: from)
            }
            .accessibilityHidden(true)
        }
    }
}
