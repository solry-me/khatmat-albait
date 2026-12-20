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
    var openFamily: () -> Void = {}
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
        case done(Int, String)
        case next(Int)

        var id: String {
            switch self {
            case .basmala(let s): return "b\(s)"
            case .page(let p): return "p\(p)"
            case .verse(let r): return "v\(r.sura):\(r.aya)"
            case .done(let s, _): return "d\(s)"
            case .next(let s): return "n\(s)"
            }
        }
    }

    /// The basmala opens the sura as its own card (At-Tawba has none; Al-Fatiha's is verse 1),
    /// until it's swiped or verse 1 is read.
    private func showsBasmala(_ section: ReaderSection) -> Bool {
        guard let first = section.unread.first, first.aya == 1 else { return false }
        return !basmalaRead.contains(first.sura) && model.quran.displayParts(first).basmala != nil
    }

    /// The sura's unread verses, limited to the assigned part when reading for the family.
    private func items(for section: ReaderSection) -> [Item] {
        let s = section.sura
        var out: [Item] = showsBasmala(section) ? [.basmala(s)] : []
        var lastPage: Int?
        for ref in section.unread {
            let page = model.quran.page(of: ref)
            if let lastPage, page != lastPage { out.append(.page(page)) }
            lastPage = page
            out.append(.verse(ref))
        }
        if section.unread.isEmpty { out.append(.done(s, section.doneText)) }
        if s < model.readerSuras.upperBound { out.append(.next(s + 1)) }
        return out
    }

    private var ink: Color { night ? Color(Palette.pageNightInk) : Palette.ink }

    var body: some View {
        let section = ReaderSection(sura, model: model)
        // The basmala card is read first when reading starts at the top of the sura.
        let basmalaCurrent = showsBasmala(section) && anchor.aya == 1
        let focus = basmalaCurrent ? nil : section.current(from: anchor)
        VStack(spacing: 0) {
            header(section, focus: focus)
            ScrollViewReader { proxy in
                List {
                    ForEach(items(for: section)) { item in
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
                .paperSheet()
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

    private func header(_ section: ReaderSection, focus: VerseRef?) -> some View {
        let info = model.quran.sura(sura)
        let read = section.read.count
        let verse = focus ?? anchor
        let page = model.quran.page(of: verse)
        // The juz of the verse being read, not of its page's first verse: four juz begin mid-page
        // (3:93 on page 62, 5:82 on 121, 9:93 on 201, 46:1 on 502), and the header said «الجزء ٣»
        // over the opening verses of juz 4.
        let place = model.readerPart.map { "\(Copy.Reader.familyPart($0.juz))\n\(Copy.Reader.page(page))" }
            ?? "\(Copy.Reader.juz(model.quran.juz(of: verse)))، \(Copy.Reader.page(page))"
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
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if typeSize.isAccessibilitySize {
                        // Keep today's pages reachable even before the first verse of this sura.
                        Button { showRead = true } label: {
                            // The chevron beside the sura's name read as "choose a sura" (r32): it
                            // sits by the words for where it goes, the verses read.
                            VStack(spacing: 2) {
                                title
                                location
                                HStack(spacing: 4) {
                                    Text(Copy.Reader.readTitle).font(Typo.captionBold)
                                    Image(systemName: "chevron.forward")
                                        .font(.system(size: 12, weight: .bold))
                                        .accessibilityHidden(true)
                                }
                                .foregroundStyle(cream)
                                .padding(.top, 2)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(Copy.Reader.sura(info.name))، \(place)، \(Copy.Reader.readTitle)")
                        .accessibilityValue(section.summary)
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
                SlimProgress(value: Double(read) / Double(max(1, section.total)))
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frosted(radius: 26, tint: Palette.teal.opacity(0.94))

            // The family part open here is no longer this reader's: its line replaces the
            // progress, at every text size, and the verses stay where they are (r36 #4).
            if let change = model.readerPartChange {
                FamilyPartNotice(change: change, ink: ink, openFamily: openFamily)
            } else if !typeSize.isAccessibilitySize {
                progressRow(section)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: read)
    }

    private func progressRow(_ section: ReaderSection) -> some View {
        let read = section.read.count
        // Read verses on the right (they went that way), today's pages on the left.
        return HStack(spacing: 8) {
            // The verses already read, to put one back. It opens something, so it is a clear
            // glass capsule with a chevron, the app's small second action (GLASS.md); it was a
            // soft saffron count badge, which reads as a label, and saffron is for the main
            // action. Until a verse of this sura is read there is nothing to open, and the bar
            // in the card already says so.
            if read > 0 {
                Button { showRead = true } label: {
                    HStack(spacing: 6) {
                        if read == section.total { ListCheck(kind: .done, size: 14) }
                        Text(section.summary)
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
                guard !model.readerMarks.contains(ref) else { return }
                model.toggleVerse(ref)
                anchor = ref
            }
        case .done(_, let text):
            // The words in ink with iOS's bare palm check: no seal tick, and a sentence is never
            // coloured (GLASS.md: colour stays on ticks and the main action).
            HStack(spacing: 8) {
                ListCheck(kind: .done, size: 18)
                Text(text).font(Typo.display(18)).foregroundStyle(ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        case .next(let s):
            NextSuraRow(name: model.quran.sura(s).name, night: night) { goToSura(s) }
        }
    }

    /// Only the active card can be marked. Both swipe directions and VoiceOver use the same action.
    @ViewBuilder private func readingRow(_ card: VerseCard, mark: @escaping () -> Void) -> some View {
        // Nothing to mark once the part has moved on or the household has finished.
        if card.current && model.readerPartChange == nil {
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
        // Four parts begin mid-page. The first uncredited verse may even be in the next sura.
        let start: VerseRef
        if model.readerPart != nil {
            let refs = model.readerVerses(onPage: page)
            let read = model.readerMarks
            start = refs.first { !read.contains($0) } ?? refs.first ?? quran.firstVerse(onPage: page)
        } else {
            // A gap can begin mid-page (46:1 on page 502, after a finished sura 45): land on the
            // page's first unread verse, not on «تمّت السورة» (r28 #10).
            let refs = quran.verses(onPage: page)
            start = refs.first { !model.readVerses.contains($0) } ?? quran.firstVerse(onPage: page)
        }
        sura = start.sura
        anchor = start
        let section = ReaderSection(sura, model: model)
        let target = section.current(from: start) ?? start
        scrollTarget = target.aya == 1 && showsBasmala(section) ? "b\(target.sura)" : "v\(target.sura):\(target.aya)"
    }

    private func goToSura(_ s: Int) {
        let section = ReaderSection(s, model: model)
        guard let first = section.first else { return }
        sura = s
        anchor = first
        model.readerPage = model.quran.page(of: first)
        scrollTarget = items(for: section).first?.id
    }
}

/// The cards, progress, history and index all describe the same slice of the sura.
private struct ReaderSection {
    let sura: Int
    let first: VerseRef?
    let read: [VerseRef]
    let unread: [VerseRef]
    let doneText: String

    @MainActor init(_ sura: Int, model: AppModel) {
        self.sura = sura
        let refs = model.readerVerses(inSura: sura)
        let marked = model.readerMarks
        first = refs.first
        read = refs.filter(marked.contains)
        unread = refs.filter { !marked.contains($0) }
        if let part = model.readerPart, model.circles.assignment(part)?.done == true {
            doneText = Copy.Reader.partDone
        } else {
            doneText = refs.count == model.quran.sura(sura).ayas ? Copy.Reader.suraDone : Copy.Reader.versesDone
        }
    }

    var total: Int { read.count + unread.count }
    var summary: String { unread.isEmpty ? doneText : Copy.Reader.suraProgress(read.count, total) }

    func current(from anchor: VerseRef) -> VerseRef? {
        unread.first { $0 >= anchor } ?? unread.first
    }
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
            let target = model.shownTargetToday
            Text(target > 0
                 ? (model.readerPart != nil ? Copy.Reader.personalToday(model.pagesReadToday, target)
                                            : Copy.Reader.todayPages(model.pagesReadToday, target))
                 : model.pagesReadToday > 0 ? Copy.Home.pagesToday(model.pagesReadToday)
                 : (model.isPausedToday ? Copy.Home.restToday : Copy.Home.noWirdToday))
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
        .frosted(radius: 22, tint: fill)
        // A solid card on the reader's own page, paper or night whatever the app's theme (its fill
        // is opaque so the night page never shows a white card under it): it holds the Quran.
        // Read, not pressed. The current verse is its filled number and full ink, never a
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
            // The number in a deeper amber by day: the paper's gold was 3.4:1 for this small print.
            Text(Copy.Reader.page(page)).font(Typo.small)
                .foregroundStyle(night ? gold : Color(Palette.markerPaperText)).fixedSize()
            Rectangle().fill(gold.opacity(0.35)).frame(height: 1)
        }
        .padding(.vertical, 2)
        // The page turn is said once; the hairlines are silent (it was hidden, so someone reading
        // ahead with VoiceOver missed where a page began; r39 #9).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Reader.page(page))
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
        let section = ReaderSection(sura, model: model)
        let refs = section.read
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: Copy.Reader.readTitle, subtitle: typeSize.isAccessibilitySize ? nil : Copy.Reader.readHint)
                .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 8)
            List {
                if typeSize.isAccessibilitySize {
                    // Scroll the summary with the verses so it can't crowd out the undo actions.
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.summary)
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
        // A family part that has moved on keeps its marks as they were.
        .disabled(model.readerPartChange != nil)
    }
}

/// The suras in this reading, with how far you are in each.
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
            List(model.readerSuras, id: \.self) { s in
                let info = model.quran.sura(s)
                let section = ReaderSection(s, model: model)
                let read = section.read.count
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
                            Text(read > 0 && read < section.total ? section.summary : Copy.Reader.ayas(section.total))
                                .font(Typo.small).foregroundStyle(Palette.ink2)
                        }
                        Spacer()
                        if read == section.total { ListCheck(kind: .done) }
                        Chevron()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(s == current ? .isSelected : [])
                .accessibilityValue(read == section.total ? section.doneText : "")
                .listRowBackground(Color.clear)
                .id(s)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // Opens where you are, not at al-Fatiha: the sura before yours at the top, so the
            // current one sits second and no half-cut row hangs under the title (r67).
            .onAppear { proxy.scrollTo(max(model.readerSuras.lowerBound, current - 1), anchor: .top) }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
