import SwiftUI
import WirdCore

/// The mushaf one verse per card, read in order. The current verse has its number filled saffron
/// and its words in full ink; the ones after it wait, a little dimmed. Swiping the current verse
/// sends it off the screen (it's read) and the next one comes forward; pressing its number does the
/// same. The first few times the card shows the gesture itself (`VerseCard.teaches`): there is no
/// button under it (owner, 23 Dec 2026: "i though we had a swipe gesture"). Read verses leave the list;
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
    /// Suras whose basmala card has been dismissed this session (it isn't a numbered verse,
    /// so it isn't saved; it disappears for good once verse 1 is read).
    @State private var basmalaRead: Set<Int> = []
    /// Verses marked with a swipe or a press so far, on this phone: after three the gesture is known.
    @AppStorage(VerseCard.learnedKey) private var marked = 0
    /// Bumped when a whole page is marked, for its tap of success.
    @State private var pagesMarked = 0

    private enum Item: Identifiable {
        case basmala(Int)
        case page(Int)
        case verse(VerseRef)
        case pageEnd(PageEnd)
        case done(Int, String)
        case next(Int)

        var id: String {
            switch self {
            case .basmala(let s): return "b\(s)"
            case .page(let p): return "p\(p)"
            case .verse(let r): return "v\(r.sura):\(r.aya)"
            case .pageEnd(let e): return "e\(e.page)"
            case .done(let s, _): return "d\(s)"
            case .next(let s): return "n\(s)"
            }
        }
    }

    /// Where a page (or the sura, or the part) ends here, with two or more verses of it still to
    /// mark. A day of twenty pages is some two hundred verses: swiping each one suits a few pages,
    /// so whoever reads on by scrolling marks the page with one tap at its end.
    private struct PageEnd: Equatable {
        let page: Int
        let refs: [VerseRef]
        let title: String
    }

    private func pageEnd(_ refs: [VerseRef], on page: Int) -> PageEnd? {
        guard refs.count > 1, let last = refs.last, model.readerPartChange == nil else { return nil }
        // «قرأتُ صفحة ١٠١» only when the tap does finish that page: page 604 holds three suras.
        let marks = model.readerMarks
        let rest = model.quran.verses(onPage: page).filter { !marks.contains($0) && !refs.contains($0) }
        let title = rest.isEmpty ? Copy.Reader.markPage(page)
            : (last.aya == model.quran.sura(last.sura).ayas ? Copy.Reader.markToSuraEnd : Copy.Reader.markToHere)
        return PageEnd(page: page, refs: refs, title: title)
    }

    /// The basmala opens the sura as its own card (At-Tawba has none; Al-Fatiha's is verse 1),
    /// until it's dismissed or verse 1 is read.
    private func showsBasmala(_ section: ReaderSection) -> Bool {
        guard let first = section.unread.first, first.aya == 1 else { return false }
        return !basmalaRead.contains(first.sura) && model.quran.displayParts(first).basmala != nil
    }

    /// The sura's unread verses, limited to the assigned part when reading for the family.
    private func items(for section: ReaderSection) -> [Item] {
        let s = section.sura
        var out: [Item] = showsBasmala(section) ? [.basmala(s)] : []
        var lastPage: Int?
        var onPage: [VerseRef] = []
        func closePage() {
            if let lastPage, let end = pageEnd(onPage, on: lastPage) { out.append(.pageEnd(end)) }
            onPage = []
        }
        for ref in section.unread {
            let page = model.quran.page(of: ref)
            if let last = lastPage, page != last {
                closePage()
                out.append(.page(page))
            }
            lastPage = page
            onPage.append(ref)
            out.append(.verse(ref))
        }
        closePage()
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
                .scrollIfTooTall()
                .layoutPriority(1)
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
                        var transaction = Transaction(animation: reduceMotion ? nil : .easeInOut(duration: 0.3))
                        transaction.disablesAnimations = reduceMotion
                        withTransaction(transaction) { proxy.scrollTo(id, anchor: id.hasPrefix("e") ? .center : .top) }
                        scrollTarget = nil
                    }
                }
            }
            // Even a wrapped family notice must leave a viewport for the verses.
            .frame(minHeight: 144)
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
        .sensoryFeedback(.success, trigger: pagesMarked)
        .sheet(isPresented: $showIndex) {
            ReaderIndexSheet(sura: sura, page: model.readerPage) { place in
                switch place {
                case .sura(let s): goToSura(s)
                case .juz(let j): go(to: model.quran.firstVerse(ofJuz: j))
                case .page(let p):
                    model.readerPage = p
                    jump(to: p)
                }
            }
            .presentationDetents([.large])
            .paperSheet()
        }
        .sheet(isPresented: $showRead) {
            ReadVersesSheet(sura: sura)
                .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
                .paperSheet()
        }
        .task {
            if ScreenshotMode.screen?.hasPrefix("reader-index") == true { showIndex = true }
            if ScreenshotMode.screen == "reader-pageend" {
                // Down to where this page ends, once the opening scroll has settled.
                try? await Task.sleep(for: .milliseconds(1200))
                scrollTarget = "e\(model.readerPage)"
            }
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
            // Give a long location the full width below the controls.
            VStack(spacing: 9) {
                let index = SuraCardTile(symbol: "list.bullet", label: Copy.Reader.suraIndex, night: night) {
                    showIndex = true
                }
                let settings = SuraCardTile(symbol: "gearshape", label: Copy.Reader.settings, night: night, action: openSettings)
                let location = VStack(spacing: 2) {
                    Text(Copy.Reader.sura(info.name)).font(Typo.display(22)).foregroundStyle(cream)
                    Text(place).font(Typo.captionBold).foregroundStyle(cream.opacity(0.88))
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                ViewThatFits(in: .horizontal) {
                    if !typeSize.isAccessibilitySize {
                        HStack(spacing: 12) {
                            index
                            Spacer(minLength: 0)
                            location.fixedSize()
                            Spacer(minLength: 0)
                            settings
                        }
                    }
                    VStack(spacing: 4) {
                        HStack(spacing: 12) {
                            index
                            Spacer(minLength: 0)
                            settings
                        }
                        if typeSize.isAccessibilitySize {
                            // The location opens history when the separate progress row is absent.
                            Button { showRead = true } label: {
                                VStack(spacing: 4) {
                                    location
                                    HStack(spacing: 4) {
                                        Text(Copy.Reader.readTitle).font(Typo.captionBold)
                                        Image(systemName: "chevron.forward")
                                            .font(.system(size: 12, weight: .bold))
                                            .accessibilityHidden(true)
                                    }
                                    .foregroundStyle(cream)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(Copy.Reader.sura(info.name))، \(place)، \(Copy.Reader.readTitle)")
                            .accessibilityValue(section.summary)
                        } else {
                            location
                        }
                    }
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
        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85), value: read)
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
                        // Named for what it opens. It carried «٧٢ من ١١١ آية», a fourth pair of numbers
                        // at the top of the page saying what the card's bar already shows.
                        Text(Copy.Reader.readTitle)
                        Chevron()
                    }
                }
                .buttonStyle(SecondaryButtonStyle(height: 36, fullWidth: false))
                .accessibilityValue(section.summary)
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
            let first = VerseRef(s, 1)
            readingRow(number: nil, text: model.quran.displayParts(first).basmala ?? "",
                       current: basmalaCurrent, start: first) {
                _ = basmalaRead.insert(s)
            }
        case .page(let p):
            PageDivider(page: p, night: night)
        case .verse(let ref):
            readingRow(number: ref.aya, text: model.quran.displayParts(ref).body,
                       current: ref == focus, start: ref) {
                guard !model.readerMarks.contains(ref) else { return }
                model.toggleVerse(ref)
                anchor = ref
            }
        case .pageEnd(let end):
            Button { markPageEnd(end) } label: {
                // No check on it: a tick says done, and this is still to press.
                Text(end.title)
            }
            .buttonStyle(SecondaryButtonStyle(height: 48, fullWidth: false))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        case .done(let s, let text):
            VStack(spacing: 14) {
                // The words in ink with iOS's bare palm check: no seal tick, and a sentence is never
                // coloured (GLASS.md: colour stays on ticks and the main action).
                HStack(spacing: 8) {
                    ListCheck(kind: .done, size: 18)
                    Text(text).font(Typo.display(18)).foregroundStyle(ink)
                }
                .accessibilityElement(children: .combine)
                // Read verses leave the list, so a finished sura had no words left to read.
                if model.readerPart == nil {
                    Button(Copy.Reader.readAgain) {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                            basmalaRead.remove(s)
                            model.readAgain(sura: s)
                        }
                        goToSura(s)
                    }
                    .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        case .next(let s):
            NextSuraRow(name: model.quran.sura(s).name, night: night) { goToSura(s) }
        }
    }

    /// Recheck ownership at activation too: a sync can arrive during a swipe.
    @ViewBuilder private func readingRow(number: Int?, text: String, current: Bool, start: VerseRef,
                                         mark: @escaping () -> Void) -> some View {
        let markRead: () -> Void = {
            guard model.readerPartChange == nil else { return }
            var transaction = Transaction(animation: reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85))
            transaction.disablesAnimations = reduceMotion
            withTransaction(transaction, mark)
            marked += 1
            // A turn later: the list's tap-to-show-the-bar also fires on the verse's number and
            // would undo this straight away (r40 #1).
            DispatchQueue.main.async { model.readerFocus = true }
        }
        let select: () -> Void = {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                // The basmala and verse 1 share an anchor. Selecting verse 1 skips the
                // introduction without recording a verse.
                if number == 1 { basmalaRead.insert(start.sura) }
                anchor = start
            }
        }
        let card = VerseCard(number: number, text: text, current: current, night: night,
                             fontSize: model.settings.readerFontSize,
                             teaches: ScreenshotMode.screen.map { $0 == "reader-teach" } ?? (marked < VerseCard.learnedAfter),
                             select: select,
                             markRead: current && model.readerPartChange == nil ? markRead : nil)
        if number == nil {
            swipeable(card)
        } else {
            swipeable(card).contextMenu { VerseMenu(ref: start, sura: model.quran.sura(start.sura).name, text: text) }
        }
    }

    @ViewBuilder private func swipeable(_ card: VerseCard) -> some View {
        if let action = card.markRead {
            card
                .swipeActions(edge: .leading, allowsFullSwipe: true) { swipeButton(card.actionTitle, action) }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) { swipeButton(card.actionTitle, action) }
        } else {
            card
        }
    }

    /// The whole page at once: its cards go and the next page's first verse comes to the top.
    private func markPageEnd(_ end: PageEnd) {
        guard model.readerPartChange == nil, let last = end.refs.last else { return }
        var transaction = Transaction(animation: reduceMotion ? nil : .easeInOut(duration: 0.35))
        transaction.disablesAnimations = reduceMotion
        withTransaction(transaction) {
            basmalaRead.insert(last.sura)
            model.markVerses(end.refs, on: end.page)
            anchor = last
        }
        pagesMarked += 1
        let section = ReaderSection(sura, model: model)
        scrollTarget = section.current(from: last).map { "v\($0.sura):\($0.aya)" } ?? "d\(sura)"
        DispatchQueue.main.async { model.readerFocus = true }
    }

    private func swipeButton(_ title: String, _ markRead: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: markRead) {
            Label(title, systemImage: "checkmark")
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

    /// A verse to read from (a juz's opening), or the first unread one after it.
    private func go(to ref: VerseRef) {
        guard ref.aya > 1 else { return goToSura(ref.sura) }
        sura = ref.sura
        anchor = ref
        model.readerPage = model.quran.page(of: ref)
        let target = ReaderSection(ref.sura, model: model).current(from: ref) ?? ref
        scrollTarget = "v\(target.sura):\(target.aya)"
    }
}

/// The cards, progress, history and index all describe the same slice of the sura.
struct ReaderSection {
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
/// wait, a little dimmed. Marking the current one read is a swipe to either side, or a press on its
/// number. Until that is known the card says so in a line under it, and now and then slides a little to
/// show the palm and the tick behind it, as a swipe does.
/// `number` nil is the basmala card: centred, with no badge; a press anywhere on it moves on.
struct VerseCard: View {
    /// How many verses someone marks before the card stops showing how.
    static let learnedAfter = 3
    static let learnedKey = "versesMarkedByHand"

    @Environment(\.dynamicTypeSize) private var typeSize
    let number: Int?
    let text: String
    let current: Bool
    let night: Bool
    let fontSize: Double
    /// Show the gesture on the current verse.
    var teaches = false
    /// Say it in words too (onboarding's step already does, in its subtitle).
    var saysHow = true
    /// How far a finger has it now (onboarding's own drag; the reader's is the list's).
    var pull: CGFloat = 0
    let select: () -> Void
    let markRead: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @State private var nudge: CGFloat = 0

    var actionTitle: String { number == nil ? Copy.Reader.continueBasmala : Copy.Reader.markVerse }

    var body: some View {
        if let markRead {
            let slid = pull + nudge
            VStack(spacing: 8) {
                Group {
                    if number == nil { Button(action: markRead) { face }.buttonStyle(.plain) } else { face }
                }
                .accessibilityAction(named: Text(actionTitle), markRead)
                .accessibilityHint(number == nil ? Copy.Reader.basmalaHint : Copy.Reader.markVerseVoiceOverHint)
                .environment(\.layoutDirection, direction)
                .offset(x: slid)
                // What a swipe uncovers: palm and its tick, on the side the card slid away from.
                .background(alignment: slid < 0 ? .trailing : .leading) {
                    if slid != 0 {
                        Image(systemName: "checkmark").font(.system(size: 19, weight: .bold))
                            .foregroundStyle(Palette.onAccent)
                            .frame(width: 58)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: slid < 0 ? .trailing : .leading)
                            .background(Palette.palm, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .accessibilityHidden(true)
                    }
                }
                // The slide is in points across the screen: a right-to-left page turns an offset round,
                // so a card would leave against the finger.
                .environment(\.layoutDirection, .leftToRight)
                if teaches && saysHow {
                    Text(Copy.Reader.swipeHow).font(Typo.captionBold)
                        .foregroundStyle((night ? Color(Palette.pageNightInk) : Palette.ink).opacity(0.75))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .task(id: teaches && pull == 0) { await showGesture() }
        } else if current {
            // Still readable after reassignment, with no invitation to mark it.
            face
        } else {
            Button(action: select) { face }
                .buttonStyle(.plain)
                // The button's own action starts here; a named action said it twice (r42).
                .accessibilityHint(Copy.Reader.startHere)
        }
    }

    /// The card slides aside and springs back, now and then, for as long as it teaches.
    private func showGesture() async {
        // To the right, where the verses already read are.
        if ScreenshotMode.screen == "reader-teach" { nudge = 62; return }
        guard teaches, pull == 0, !reduceMotion, ScreenshotMode.screen == nil else { nudge = 0; return }
        try? await Task.sleep(for: .seconds(1.4))
        while !Task.isCancelled {
            withAnimation(.easeInOut(duration: 0.4)) { nudge = 62 }
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { nudge = 0 }
            try? await Task.sleep(for: .seconds(5))
        }
        nudge = 0
    }

    private var face: some View {
        let centered = number == nil
        let ink = night ? Color(Palette.pageNightInk) : Color(Palette.pageInk)
        let fill = night ? Palette.plainCardNight : Color(hex: 0xFFFCF5)
        let words = Text(text)
            .font(Typo.quran(fontSize))
            .foregroundStyle(ink.opacity(current ? 1 : 0.84))
            .lineSpacing(fontSize * 0.3)
            .multilineTextAlignment(centered ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            .padding(.vertical, 4)
        return Group {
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
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: number.map { Copy.Reader.spokenVerse($0, text) } ?? text))
        .accessibilityValue(current && number != nil ? Copy.Reader.currentVerse : "")
    }

    /// The current verse's number marks it read when pressed, for a thumb that would rather not swipe.
    @ViewBuilder private func verseNumber(_ number: Int) -> some View {
        if let markRead {
            Button(action: markRead) {
                numberDisc(number).padding(4).contentShape(Circle())
            }
            .buttonStyle(StepButtonStyle())
            .padding(-4)
        } else {
            numberDisc(number)
        }
    }

    private func numberDisc(_ number: Int) -> some View {
        let badgeFill = current ? Palette.saffron : (night ? Color(hex: 0x37322E) : Color(hex: 0xF3E9D6))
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

/// Held down, a verse can be copied or sent, exactly as written and with its place («﴿…﴾ [الكهف: ١٠]»,
/// as verses are quoted in Arabic).
private struct VerseMenu: View {
    let ref: VerseRef
    let sura: String
    let text: String

    var body: some View {
        let quote = Copy.Reader.quote(text, sura: sura, aya: ref.aya)
        Button { UIPasteboard.general.string = quote } label: {
            Label(Copy.Reader.copyVerse, systemImage: "doc.on.doc")
        }
        ShareLink(item: quote) { Label(Copy.Reader.shareVerse, systemImage: "square.and.arrow.up") }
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
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(night ? Color(hex: 0x3B301D) : Palette.saffronSoft))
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
