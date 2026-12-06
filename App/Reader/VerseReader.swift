import SwiftUI
import WirdCore

/// The mushaf one verse per card, a sura per scroll. Swiping a verse (either way) marks it read,
/// and swiping again undoes it; the number badge does the same on tap. A page counts toward today
/// once all its verses are read, or at once with «قرأتُ هذه الصفحة» at the page's end. The bar at
/// the top shows how far through the sura you are.
struct VerseReader: View {
    @Environment(AppModel.self) private var model
    let night: Bool
    var openSettings: () -> Void

    @State private var sura = 1
    @State private var visible: Set<VerseRef> = []
    @State private var topVerse = VerseRef(1, 1)
    @State private var scrollTarget: String?
    @State private var showIndex = false
    @State private var didAppear = false
    /// False while a jump is landing, so the visibility churn doesn't hide the tray.
    @State private var settled = false

    private enum Item: Identifiable {
        case opening(Int)
        case verse(VerseRef)
        case pageEnd(Int)
        case next(Int)

        var id: String {
            switch self {
            case .opening(let s): return "o\(s)"
            case .verse(let r): return "v\(r.sura):\(r.aya)"
            case .pageEnd(let p): return "p\(p)"
            case .next(let s): return "n\(s)"
            }
        }
    }

    private func items(for sura: Int) -> [Item] {
        let quran = model.quran
        let n = quran.sura(sura).ayas
        var out: [Item] = [.opening(sura)]
        for aya in 1...n {
            let ref = VerseRef(sura, aya)
            out.append(.verse(ref))
            let page = quran.page(of: ref)
            let following = aya < n ? quran.page(of: VerseRef(sura, aya + 1))
                : (sura < 114 ? quran.page(of: VerseRef(sura + 1, 1)) : Quran.pageCount + 1)
            if following != page { out.append(.pageEnd(page)) }
        }
        if sura < 114 { out.append(.next(sura + 1)) }
        return out
    }

    private var ink: Color { night ? Color(Palette.pageNightInk) : Palette.ink }

    var body: some View {
        let info = model.quran.sura(sura)
        VStack(spacing: 0) {
            header(info)
            ScrollViewReader { proxy in
                List {
                    ForEach(items(for: sura)) { item in
                        row(item)
                            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .environment(\.defaultMinListRowHeight, 1)
                .simultaneousGesture(TapGesture().onEnded { if model.readerFocus { model.readerFocus = false } })
                .onChange(of: scrollTarget) { _, id in
                    guard let id else { return }
                    DispatchQueue.main.async {
                        proxy.scrollTo(id, anchor: .top)
                        scrollTarget = nil
                    }
                }
            }
        }
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            jump(to: model.readerPage)
        }
        .onChange(of: model.readerJump) { _, _ in jump(to: model.readerPage) }
        .onChange(of: visible) { _, now in
            guard let top = now.min(), top != topVerse else { return }
            topVerse = top
            model.readerPage = model.quran.page(of: top)
            if settled { model.readerFocus = true }
        }
        .sheet(isPresented: $showIndex) {
            SuraIndexSheet(current: sura) { goToSura($0) }
                .presentationDetents([.large])
                .paperSheet()
        }
    }

    // MARK: Header

    private func header(_ info: SuraInfo) -> some View {
        let read = model.versesRead(inSura: sura)
        let done = read == info.ayas
        let page = model.quran.page(of: topVerse)
        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                RoundStepButton(symbol: "list.bullet", label: Copy.Reader.suraIndex) { showIndex = true }
                Spacer(minLength: 0)
                VStack(spacing: 1) {
                    Text(Copy.Reader.sura(info.name)).font(Typo.display(22)).foregroundStyle(ink)
                    Text("\(Copy.Reader.juz(model.quran.juz(ofPage: page))) · \(Copy.Reader.page(page))")
                        .font(Typo.caption).foregroundStyle(ink.opacity(0.6))
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                // (Not textformat.size: in Arabic it draws «عع», which reads like "٤٤".)
                RoundStepButton(symbol: "slider.horizontal.3", label: Copy.Reader.fontSize, action: openSettings)
            }
            // How far through the sura.
            HStack(spacing: 10) {
                ChunkyProgress(value: Double(read) / Double(info.ayas), fill: done ? Palette.palm : Palette.saffron)
                    .scaleEffect(y: 0.85)
                Text(done ? Copy.Reader.suraDone : Copy.Reader.suraProgress(read, info.ayas))
                    .font(Typo.smallBold).foregroundStyle(ink.opacity(0.85))
                    .contentTransition(.numericText())
                    .fixedSize()
            }
            // Today's pages, and the hint until the first swipe.
            HStack(spacing: 6) {
                Image(systemName: model.isWirdDone ? "checkmark.circle.fill" : "sun.horizon.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(model.isWirdDone ? Palette.palm : Palette.saffron)
                Text("\(Copy.Home.wirdLabel): \(Copy.Reader.todayCounter(model.pagesReadToday, model.targetToday))")
                    .font(Typo.smallBold).foregroundStyle(ink.opacity(0.7))
                    .contentTransition(.numericText())
                Spacer(minLength: 8)
                if model.readVerses.isEmpty {
                    Label(Copy.Reader.swipeHint, systemImage: "hand.draw.fill")
                        .font(Typo.small).foregroundStyle(ink.opacity(0.6))
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: read)
        .animation(.spring(response: 0.4), value: model.pagesReadToday)
    }

    // MARK: Rows

    @ViewBuilder private func row(_ item: Item) -> some View {
        switch item {
        case .opening(let s):
            SuraOpening(sura: s, night: night, fontSize: model.settings.readerFontSize)
        case .verse(let ref):
            let read = model.readVerses.contains(ref)
            VerseCard(ref: ref, text: model.quran.displayParts(ref).body, read: read, night: night,
                      fontSize: model.settings.readerFontSize) { toggle(ref) }
                .onAppear { visible.insert(ref) }
                .onDisappear { visible.remove(ref) }
                .swipeActions(edge: .leading, allowsFullSwipe: true) { swipeButton(ref, read: read) }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) { swipeButton(ref, read: read) }
        case .pageEnd(let p):
            PageEndRow(page: p, done: model.isPageFullyRead(p), night: night) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { model.markPageVerses(p) }
            }
        case .next(let s):
            NextSuraRow(name: model.quran.sura(s).name, night: night) { goToSura(s) }
        }
    }

    private func swipeButton(_ ref: VerseRef, read: Bool) -> some View {
        Button { toggle(ref) } label: {
            Label(read ? Copy.Reader.unmarkVerse : Copy.Reader.markVerse,
                  systemImage: read ? "arrow.uturn.backward" : "checkmark")
        }
        .tint(read ? Color(hex: 0x8A8478) : Palette.palm)
    }

    private func toggle(_ ref: VerseRef) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { model.toggleVerse(ref) }
    }

    // MARK: Navigation

    private func jump(to page: Int) {
        let first = model.quran.firstVerse(onPage: page)
        settled = false
        sura = first.sura
        topVerse = first
        scrollTarget = first.aya == 1 ? "o\(first.sura)" : "v\(first.sura):\(first.aya)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { settled = true }
    }

    private func goToSura(_ s: Int) {
        settled = false
        sura = s
        topVerse = VerseRef(s, 1)
        model.readerPage = model.quran.page(of: VerseRef(s, 1))
        scrollTarget = "o\(s)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { settled = true }
    }
}

/// One verse on a card: the text, and its number in a badge that turns into a check once read.
struct VerseCard: View {
    let ref: VerseRef
    let text: String
    let read: Bool
    let night: Bool
    let fontSize: Double
    var toggle: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let ink = night ? Color(Palette.pageNightInk) : Color(Palette.pageInk)
        let fill = read ? (night ? Color(hex: 0x1E3A2B) : Color(hex: 0xE2F3E7))
                        : (night ? Color(hex: 0x1F2235) : Color(hex: 0xFFFCF5))
        let stroke = read ? Palette.palm : (night ? Color.white.opacity(0.16) : Color(hex: 0x141414).opacity(0.85))
        HStack(alignment: .center, spacing: 12) {
            Text(text)
                .font(Typo.quran(fontSize))
                .foregroundStyle(ink)
                .lineSpacing(fontSize * 0.3)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            Button(action: toggle) {
                ZStack {
                    Circle().fill(read ? Palette.palm : (night ? Color(hex: 0x2A2E45) : Color(hex: 0xFFE7B3)))
                    Circle().strokeBorder(read ? Palette.palm : (night ? Color.white.opacity(0.3) : Color(hex: 0x141414)), lineWidth: 1.5)
                    if read {
                        Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Text(ref.aya.ar).font(Typo.display(ref.aya > 99 ? 11 : 13)).foregroundStyle(ink)
                    }
                }
                .frame(width: 36, height: 36)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(read ? Copy.Reader.unmarkVerse : Copy.Reader.markVerse)
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .background(shape.fill(fill))
        .overlay(shape.strokeBorder(stroke, lineWidth: 1.5))
        .sensoryFeedback(.success, trigger: read) { _, new in new }
    }
}

/// The start of a sura: its name in the ornamented frame, then the basmala (not for At-Tawba,
/// and Al-Fatiha's basmala is its first verse).
struct SuraOpening: View {
    let sura: Int
    let night: Bool
    let fontSize: Double

    var body: some View {
        let quran = Quran.shared
        let gold = Color(night ? Palette.markerNight : Palette.markerPaper)
        let ink = night ? Color(Palette.pageNightInk) : Color(Palette.pageInk)
        VStack(spacing: 6) {
            SuraHeader(name: quran.sura(sura).name, color: gold)
            if let basmala = quran.displayParts(VerseRef(sura, 1)).basmala {
                Text(basmala)
                    .font(Typo.quran(fontSize * 0.92))
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Where a mushaf page ends: its number in the star, and one tap to count the whole page.
struct PageEndRow: View {
    let page: Int
    let done: Bool
    let night: Bool
    var markAll: () -> Void

    var body: some View {
        let gold = Color(night ? Palette.markerNight : Palette.markerPaper)
        let ink = night ? Color(Palette.pageNightInk) : Color(Palette.pageInk)
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Rectangle().fill(gold.opacity(0.4)).frame(height: 1)
                PageMedallion(page: page, color: gold, ink: ink)
                Rectangle().fill(gold.opacity(0.4)).frame(height: 1)
            }
            if done {
                Label(Copy.Reader.marked, systemImage: "checkmark.circle.fill")
                    .font(Typo.smallBold).foregroundStyle(Palette.palm)
            } else {
                Button(action: markAll) {
                    Label(Copy.Reader.markRead, systemImage: "checkmark")
                        .font(Typo.smallBold)
                        .foregroundStyle(Palette.onAccent)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(Palette.saffron))
                        .overlay(Capsule().strokeBorder(Palette.edge, lineWidth: 1.5))
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 8)
    }
}

/// At the end of a sura: on to the next one.
struct NextSuraRow: View {
    let name: String
    let night: Bool
    var go: () -> Void

    var body: some View {
        let ink = night ? Color(Palette.pageNightInk) : Palette.ink
        Button(action: go) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Reader.nextSura).font(Typo.smallBold).foregroundStyle(ink.opacity(0.6))
                    Text(Copy.Reader.sura(name)).font(Typo.display(20)).foregroundStyle(ink)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.system(size: 16, weight: .bold)).foregroundStyle(ink)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(night ? Color(hex: 0x1F2235) : Palette.saffronSoft))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(night ? Color.white.opacity(0.2) : Palette.edge, lineWidth: 2))
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 10)
    }
}

/// The 114 suras, with how far you are in each.
struct SuraIndexSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let current: Int
    var pick: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.Reader.suraIndex).font(Typo.display(24)).foregroundStyle(Palette.ink)
                .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 8)
            List(1...114, id: \.self) { s in
                let info = model.quran.sura(s)
                let read = model.versesRead(inSura: s)
                Button {
                    pick(s)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        Text(s.ar)
                            .font(Typo.display(12))
                            .foregroundStyle(Palette.onAccent)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(s == current ? Palette.saffron : Palette.saffronSoft))
                            .overlay(Circle().strokeBorder(Palette.edge, lineWidth: 1.5))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Copy.Reader.sura(info.name)).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Text(Copy.Reader.ayas(info.ayas)).font(Typo.small).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        if read == info.ayas {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.palm)
                        } else if read > 0 {
                            Text(Copy.Reader.suraProgress(read, info.ayas)).font(Typo.small).foregroundStyle(Palette.ink2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
