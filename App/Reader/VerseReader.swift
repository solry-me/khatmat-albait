import SwiftUI
import WirdCore

/// The mushaf one verse per card, read in order. The current verse has its number filled saffron
/// and its words in full ink; the ones after it wait, a little dimmed. Swiping the current verse
/// sends it off the screen (it's read) and the next one comes forward. Read verses leave the list;
/// the history capsule (the sura title at accessibility sizes) opens them to undo one. A page
/// counts toward today once all its verses are read. The bar shows progress through the sura.
struct VerseReader: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let night: Bool
    var openSettings: () -> Void

    @State private var sura = 1
    /// Reading starts here (the page you opened); the first unread verse from here is current.
    @State private var anchor = VerseRef(1, 1)
    @State private var scrollTarget: String?
    @State private var showIndex = false
    @State private var showRead = false
    @State private var didAppear = false
    @State private var hasMarkedThisSession = false
    /// Suras whose basmala card has been swiped away this session (it isn't a numbered verse,
    /// so it isn't saved; it disappears for good once verse 1 is read).
    @State private var basmalaRead: Set<Int> = []

    private enum Item: Identifiable {
        case basmala(Int)
        case page(Int)
        case verse(VerseRef)
        case done(Int)
        case next(Int)

        var id: String {
            switch self {
            case .basmala(let s): return "b\(s)"
            case .page(let p): return "p\(p)"
            case .verse(let r): return "v\(r.sura):\(r.aya)"
            case .done(let s): return "d\(s)"
            case .next(let s): return "n\(s)"
            }
        }
    }

    /// The basmala opens the sura as its own card (At-Tawba has none; Al-Fatiha's is verse 1),
    /// until it's swiped or verse 1 is read.
    private func showsBasmala(_ sura: Int) -> Bool {
        model.quran.displayParts(VerseRef(sura, 1)).basmala != nil
            && !basmalaRead.contains(sura)
            && !model.readVerses.contains(VerseRef(sura, 1))
    }

    /// The sura's unread verses (the basmala first), with a slim divider where a new mushaf
    /// page begins. The sura's name is on the card at the top, so it isn't repeated here.
    private func items(for sura: Int) -> [Item] {
        let quran = model.quran
        var out: [Item] = showsBasmala(sura) ? [.basmala(sura)] : []
        var lastPage: Int?
        for aya in 1...quran.sura(sura).ayas {
            let ref = VerseRef(sura, aya)
            guard !model.readVerses.contains(ref) else { continue }
            let page = quran.page(of: ref)
            if let lastPage, page != lastPage { out.append(.page(page)) }
            lastPage = page
            out.append(.verse(ref))
        }
        if lastPage == nil { out.append(.done(sura)) }
        if sura < 114 { out.append(.next(sura + 1)) }
        return out
    }

    /// The verse being read: the first unread one from the anchor (else the first unread at all).
    private var current: VerseRef? {
        let n = model.quran.sura(sura).ayas
        let unread = (1...n).map { VerseRef(sura, $0) }.filter { !model.readVerses.contains($0) }
        return unread.first { $0 >= anchor } ?? unread.first
    }

    private var ink: Color { night ? Color(Palette.pageNightInk) : Palette.ink }

    var body: some View {
        let info = model.quran.sura(sura)
        // The basmala card is read first when reading starts at the top of the sura.
        let basmalaCurrent = showsBasmala(sura) && anchor.aya == 1
        let focus = basmalaCurrent ? nil : current
        VStack(spacing: 0) {
            header(info, focus: focus)
            ScrollViewReader { proxy in
                List {
                    ForEach(items(for: sura)) { item in
                        row(item, focus: focus, basmalaCurrent: basmalaCurrent)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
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
                        withAnimation(.easeInOut(duration: 0.3)) { proxy.scrollTo(id, anchor: .top) }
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
        .onChange(of: focus) { _, new in
            if let new { model.readerPage = model.quran.page(of: new) }
        }
        .sheet(isPresented: $showIndex) {
            SuraIndexSheet(current: sura) { goToSura($0) }
                .presentationDetents([.large])
                .paperSheet(calm: true)
        }
        .sheet(isPresented: $showRead) {
            ReadVersesSheet(sura: sura)
                .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
                .paperSheet()
        }
        .task {
            if ScreenshotMode.screen == "reader-index" { showIndex = true }
            if ScreenshotMode.screen == "reader-verses" { showRead = true }
        }
    }

    // MARK: Header

    private func header(_ info: SuraInfo, focus: VerseRef?) -> some View {
        let read = model.versesRead(inSura: sura)
        let verse = focus ?? anchor
        let page = model.quran.page(of: verse)
        // The juz of the verse being read, not of its page's first verse: four juz begin mid-page
        // (3:93 on page 62, 5:82 on 121, 9:93 on 201, 46:1 on 502), and the header said «الجزء ٣»
        // over the opening verses of juz 4.
        let place = "\(Copy.Reader.juz(model.quran.juz(of: verse)))، \(Copy.Reader.page(page))"
        let cream = Color(hex: 0xFFF6E3)
        return VStack(spacing: 10) {
            // One card holds the sura: index, name and place, settings, and progress.
            // Compact (about 84 pt), so the verses lead.
            VStack(spacing: 9) {
                HStack(spacing: 12) {
                    SuraCardTile(symbol: "list.bullet", label: Copy.Reader.suraIndex, night: night) { showIndex = true }
                    Spacer(minLength: 0)
                    let title = Text(Copy.Reader.sura(info.name))
                        .font(Typo.display(22)).foregroundStyle(cream)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    let location = Text(place).font(Typo.captionBold).foregroundStyle(cream.opacity(0.88))
                    if typeSize.isAccessibilitySize {
                        // Keep today's pages reachable even before the first verse of this sura.
                        Button { showRead = true } label: {
                            VStack(spacing: 2) {
                                HStack(spacing: 6) {
                                    title
                                    Image(systemName: "chevron.forward")
                                        .font(.system(size: 14, weight: .bold)).foregroundStyle(cream)
                                        .accessibilityHidden(true)
                                }
                                location
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(Copy.Reader.sura(info.name))، \(place)، \(Copy.Reader.readTitle)")
                        .accessibilityValue(historySummary(read, of: info.ayas))
                    } else {
                        VStack(spacing: 2) {
                            title
                            location
                        }
                    }
                    Spacer(minLength: 0)
                    // Text size and layout: the reading's own settings, so a gear (its sheet is titled for
                    // the reading, not the app). Sliders beside the index's list read as two menus (owner,
                    // 19 Dec 2026: "why is there 2 menu buttons"); «Aa» draws «عع» in Arabic, like "٤٤".
                    SuraCardTile(symbol: "gearshape", label: Copy.Reader.settings, night: night, action: openSettings)
                }
                SlimProgress(value: Double(read) / Double(info.ayas))
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frosted(radius: 26, tint: Palette.teal.opacity(0.94))

            if !typeSize.isAccessibilitySize {
                progressRow(info, read: read)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: read)
    }

    private func progressRow(_ info: SuraInfo, read: Int) -> some View {
        // Read verses on the right (they went that way), today's pages on the left.
        HStack(spacing: 8) {
            // The verses already read, to put one back. It opens something, so it is a clear
            // glass capsule with a chevron, the app's small second action (GLASS.md); it was a
            // soft saffron count badge, which reads as a label, and saffron is for the main
            // action. Until a verse of this sura is read there is nothing to open, and the bar
            // in the card already says so.
            if read > 0 {
                Button { showRead = true } label: {
                    HStack(spacing: 6) {
                        if read == info.ayas { ListCheck(kind: .done, size: 14) }
                        Text(historySummary(read, of: info.ayas))
                        Chevron()
                    }
                }
                .buttonStyle(SecondaryButtonStyle(height: 36, fullWidth: false))
                .accessibilityHint(Copy.Reader.readTitle)
                // The count's springy pop stays still with Reduce Motion on (a constant trigger
                // never fires); the number itself still changes.
                .keyframeAnimator(initialValue: CGFloat(1), trigger: reduceMotion ? 0 : read) { view, s in
                    view.scaleEffect(s)
                } keyframes: { _ in
                    KeyframeTrack {
                        SpringKeyframe(1.08, duration: 0.15)
                        SpringKeyframe(1.0, duration: 0.3)
                    }
                }
            }
            Spacer(minLength: 8)
            DailyPageCount(ink: ink)
        }
        // As tall as the capsule even before it shows, so the verses don't jump down when the
        // first one is read. 44, not 36: SecondaryButtonStyle never goes under Apple's 44 pt
        // touch target.
        .frame(minHeight: 44)
    }

    // MARK: Rows

    @ViewBuilder private func row(_ item: Item, focus: VerseRef?, basmalaCurrent: Bool) -> some View {
        switch item {
        case .basmala(let s):
            let card = VerseCard(number: nil, text: model.quran.displayParts(VerseRef(s, 1)).basmala ?? "",
                                 current: basmalaCurrent, night: night, fontSize: model.settings.readerFontSize, centered: true) {
                if !basmalaCurrent { withAnimation(.easeOut(duration: 0.25)) { anchor = VerseRef(s, 1) } }
            }
            readingRow(card) { _ = basmalaRead.insert(s) }
        case .page(let p):
            PageDivider(page: p, night: night)
        case .verse(let ref):
            let isCurrent = ref == focus
            let card = VerseCard(number: ref.aya, text: model.quran.displayParts(ref).body, current: isCurrent,
                                 night: night, fontSize: model.settings.readerFontSize) {
                // A tap on a waiting verse starts reading from there.
                if !isCurrent { withAnimation(.easeOut(duration: 0.25)) { anchor = ref } }
            }
            readingRow(card) {
                guard !model.readVerses.contains(ref) else { return }
                model.toggleVerse(ref)
                anchor = ref
            }
        case .done:
            // The words in ink with iOS's bare palm check: no seal tick, and a sentence is never
            // coloured (GLASS.md: colour stays on ticks and the main action).
            HStack(spacing: 8) {
                ListCheck(kind: .done, size: 18)
                Text(Copy.Reader.suraDone).font(Typo.display(18)).foregroundStyle(ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        case .next(let s):
            NextSuraRow(name: model.quran.sura(s).name, night: night) { goToSura(s) }
        }
    }

    /// Only the active card can be marked. Both swipe directions and VoiceOver use the same action.
    @ViewBuilder private func readingRow(_ card: VerseCard, mark: @escaping () -> Void) -> some View {
        if card.current {
            let markRead: () -> Void = {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                    mark()
                    hasMarkedThisSession = true
                }
                model.readerFocus = true
            }
            VStack(spacing: 6) {
                card.accessibilityAction(named: Text(Copy.Reader.markVerse)) { markRead() }
                if !hasMarkedThisSession {
                    // The basmala isn't a verse: swiping only puts it away, and adds nothing.
                    Text(card.number == nil ? Copy.Reader.swipeHintBasmala : Copy.Reader.swipeHint)
                        .font(Typo.caption).foregroundStyle(ink.opacity(0.78))
                        .accessibilityHidden(true) // The card already supplies this hint.
                }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: true) { swipeButton(markRead) }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) { swipeButton(markRead) }
        } else {
            card
        }
    }

    private func swipeButton(_ markRead: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: markRead) {
            Label(Copy.Reader.markVerse, systemImage: "checkmark")
        }
        .tint(Palette.palm)
    }

    // MARK: Navigation

    private func jump(to page: Int) {
        let quran = model.quran
        // Usually the top of the page. A juz opened from the family's khatmah starts at its own
        // first verse instead, when that's lower on the page (see `readerStartVerse`).
        let start = model.readerStartVerse.flatMap { quran.page(of: $0) == page ? $0 : nil }
            ?? quran.firstVerse(onPage: page)
        model.readerStartVerse = nil
        sura = start.sura
        anchor = start
        let target = current ?? start
        scrollTarget = target.aya == 1 && showsBasmala(target.sura) ? "b\(target.sura)" : "v\(target.sura):\(target.aya)"
    }

    private func goToSura(_ s: Int) {
        sura = s
        anchor = VerseRef(s, 1)
        model.readerPage = model.quran.page(of: VerseRef(s, 1))
        scrollTarget = items(for: s).first?.id
    }
}

private func historySummary(_ read: Int, of total: Int) -> String {
    read == total ? Copy.Reader.suraDone : Copy.Reader.suraProgress(read, total)
}

private struct DailyPageCount: View {
    @Environment(AppModel.self) private var model
    let ink: Color

    var body: some View {
        // The book while today's pages are still going; once they're done, iOS's bare palm
        // check (the seal with a tick was a badge, and ticks in badges are gone).
        HStack(spacing: 5) {
            Image(systemName: model.isWirdDone ? "checkmark" : "book.fill")
                .foregroundStyle(model.isWirdDone ? Palette.palmDeep : ink.opacity(0.7))
                .accessibilityHidden(true)      // the words say it
            Text(model.targetToday > 0 ? Copy.Reader.todayPages(model.pagesReadToday, model.targetToday)
                 : model.pagesReadToday > 0 ? Copy.Home.pagesToday(model.pagesReadToday) : Copy.Home.noWirdToday)
                .foregroundStyle(ink.opacity(0.7))
        }
        .font(Typo.smallBold)
    }
}

/// A round clear-glass tool on the sura card (the index, the reading's settings).
private struct SuraCardTile: View {
    let symbol: String
    let label: String
    /// The mushaf's night page: the glass turns dark over the teal, so the glyph turns cream.
    var night = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            // Tools, not the screen's main action: clear glass on the teal card. By day the glass
            // reads pale there, so the glyph is deep teal (cream was 1.8:1); at night it reads
            // dark, so cream.
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(night ? Palette.onNight : Color(hex: 0x163430))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .glassSurface(in: Circle())
        }
        .buttonStyle(GlassPressStyle())
        .accessibilityLabel(label)
    }
}

/// One verse on a card. The current verse has its saffron number and full ink; the ones after it
/// wait, a little dimmed.
/// `number` nil is the basmala card: centred, with no badge.
struct VerseCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let number: Int?
    let text: String
    let current: Bool
    let night: Bool
    let fontSize: Double
    var centered = false
    var tap: () -> Void

    var body: some View {
        let ink = night ? Color(Palette.pageNightInk) : Color(Palette.pageInk)
        let fill = night ? Color(hex: 0x232D38) : Color(hex: 0xFFFCF5)
        let words = Text(text)
            .font(Typo.quran(fontSize))
            .foregroundStyle(ink.opacity(current ? 1 : 0.84))
            .lineSpacing(fontSize * 0.3)
            .multilineTextAlignment(centered ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            .padding(.vertical, 4)
        Group {
            if typeSize.isAccessibilitySize, let number {
                // Above the first line so every line of the verse gets the full width.
                VStack(alignment: .leading, spacing: 0) {
                    verseNumber(number)
                    words
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    words
                    if let number { verseNumber(number) }
                }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .frosted(radius: 22, tint: fill.opacity(night ? 0.55 : 0.66))
        // Frosted glass over the calm sky (GLASS.md), more milk than other cards: it holds the
        // Quran. Read, not pressed. The current verse is its filled number and full ink, never a
        // yellow outline (owner, 18 Dec 2026: "idk whats with you and the yellow outline on the cards").
        .contentShape(Rectangle())
        .onTapGesture(perform: tap)
        .animation(.easeOut(duration: 0.3), value: current)
        .accessibilityElement(children: .combine)
        .accessibilityHint(current ? Copy.Reader.markVerseVoiceOverHint : "")
    }

    private func verseNumber(_ number: Int) -> some View {
        let badgeFill = current ? Palette.saffron : (night ? Color(hex: 0x263347) : Color(hex: 0xF3E9D6))
        let badgeInk = current ? Palette.onAccent : (night ? Color(hex: 0xF3EADB) : Color(hex: 0x141414))
        return ZStack {
            Circle().fill(badgeFill)
            Text(number.ar)
                .font(Typo.display(number > 99 ? 11 : 13))
                .lineLimit(1).minimumScaleFactor(0.5)      // a fixed 36 pt disc
                .foregroundStyle(badgeInk)
        }
        .frame(width: 36, height: 36)
    }
}

/// Where a new mushaf page begins: a hairline with the page number.
struct PageDivider: View {
    let page: Int
    let night: Bool

    var body: some View {
        let gold = Color(night ? Palette.markerNight : Palette.markerPaper)
        HStack(spacing: 10) {
            Rectangle().fill(gold.opacity(0.35)).frame(height: 1)
            Text(Copy.Reader.page(page)).font(Typo.small).foregroundStyle(gold).fixedSize()
            Rectangle().fill(gold.opacity(0.35)).frame(height: 1)
        }
        .padding(.vertical, 2)
        .accessibilityHidden(true)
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
                    // 70%: 60% ink measured 4.4:1 on the saffron-soft row.
                    Text(Copy.Reader.nextSura).font(Typo.smallBold).foregroundStyle(ink.opacity(0.7))
                    Text(Copy.Reader.sura(name)).font(Typo.display(20)).foregroundStyle(ink)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.system(size: 16, weight: .bold)).foregroundStyle(ink)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(night ? Color(hex: 0x1F2235) : Palette.saffronSoft))
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 10)
    }
}

/// The verses of this sura already read; swipe one to put it back.
struct ReadVersesSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let sura: Int

    var body: some View {
        let quran = model.quran
        let refs = (1...quran.sura(sura).ayas).map { VerseRef(sura, $0) }.filter { model.readVerses.contains($0) }
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: Copy.Reader.readTitle, subtitle: typeSize.isAccessibilitySize ? nil : Copy.Reader.readHint)
                .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 8)
            List {
                if typeSize.isAccessibilitySize {
                    // Scroll the summary with the verses so it can't crowd out the undo actions.
                    let total = quran.sura(sura).ayas
                    VStack(alignment: .leading, spacing: 6) {
                        Text(historySummary(refs.count, of: total))
                            .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        DailyPageCount(ink: Palette.ink)
                        if !refs.isEmpty {
                            Text(Copy.Reader.readHint).font(Typo.caption).foregroundStyle(Palette.inkSoft)
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(refs, id: \.self) { ref in
                    HStack(spacing: 12) {
                        Text(quran.displayParts(ref).body)
                            .font(Typo.quran(20))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(ref.aya.ar)
                            .font(Typo.display(12))
                            .lineLimit(1).minimumScaleFactor(0.5)      // a fixed 30 pt disc
                            .foregroundStyle(Palette.ink)       // soft fills carry ink (cream at night)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Palette.palmSoft))
                    }
                    .listRowBackground(Color.clear)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) { undo(ref) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) { undo(ref) }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func undo(_ ref: VerseRef) -> some View {
        Button { withAnimation { model.toggleVerse(ref) } } label: {
            Label(Copy.Reader.unmarkVerse, systemImage: "arrow.uturn.backward")
        }
        .tint(Color(hex: 0x8A8478))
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
            ScreenHeader(title: Copy.Reader.suraIndex)
                .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 8)
            ScrollViewReader { proxy in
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
                            .lineLimit(1).minimumScaleFactor(0.5)      // a fixed 34 pt disc
                            .foregroundStyle(s == current ? Palette.onAccent : Palette.ink)
                            .frame(width: 34, height: 34)
                            // Only the sura you're in is saffron (chosen); the rest are plain.
                            .background(Circle().fill(s == current ? Palette.saffron : Palette.well))
                        // One line under the name: the sura's length, or how far you are once
                        // started. It said «١١١ آية» there and «٧٢ من ١١١ آية» again at the row's end.
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Copy.Reader.sura(info.name)).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Text(read > 0 && read < info.ayas ? Copy.Reader.suraProgress(read, info.ayas) : Copy.Reader.ayas(info.ayas))
                                .font(Typo.small).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        if read == info.ayas { ListCheck(kind: .done) }
                        Chevron()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(s == current ? .isSelected : [])
                .accessibilityValue(read == info.ayas ? Copy.Reader.suraDone : "")
                .listRowBackground(Color.clear)
                .id(s)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // Opens where you are, not at al-Fatiha: the sura before yours at the top, so the
            // current one sits second and no half-cut row hangs under the title (r67).
            .onAppear { proxy.scrollTo(max(1, current - 1), anchor: .top) }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
