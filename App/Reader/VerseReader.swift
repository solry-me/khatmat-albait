import SwiftUI
import WirdCore

/// The mushaf one verse per card, read in order. The current verse is in full ink; the ones after it
/// wait, a little dimmed. Swiping a verse sends it off the screen (it's read) and the next one comes
/// forward. The first few times the card shows the gesture itself (`VerseCard.teaches`): there is no
/// button under it (owner, 23 Dec 2026: "i though we had a swipe gesture"). Read verses leave the list;
/// «تراجُع» on the header takes back the latest, and the reader's settings list them all. A page
/// counts toward today once all its verses are read.
struct VerseReader: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let night: Bool
    let focus: ReadingFocus
    var openFamily: () -> Void = {}
    /// Given the suras open here, for the list of their read verses.
    var openSettings: ([Int]) -> Void

    @State private var sura = 1
    /// Reading starts here (the page you opened); the first unread verse from here is current.
    @State private var anchor = VerseRef(1, 1)
    @State private var scrollTarget: String?
    /// The verse last gone to, which has some room over it (`Item.start`).
    @State private var opened: VerseRef?
    @State private var sight = Sight()
    @State private var showIndex = false
    @State private var didAppear = false
    /// Suras whose basmala card has been dismissed this session (it isn't a numbered verse,
    /// so it isn't saved; it disappears for good once verse 1 is read).
    @State private var basmalaRead: Set<Int> = []
    /// Verses marked with a swipe or a press so far, on this phone: after three the gesture is known.
    @AppStorage(VerseCard.learnedKey) private var marked = 0
    /// What was marked here since the mushaf opened, latest last: «تراجُع» takes back one at a time.
    @State private var marks: [AppModel.ReadingMark] = []
    /// Bumped when a whole page is marked, for its tap of success.
    @State private var pagesMarked = 0
    /// The row VoiceOver is sent to (`land`).
    @AccessibilityFocusState private var heard: String?

    /// The rows on screen. Not observed: nothing is drawn from it.
    private final class Sight {
        private(set) var rows: Set<String> = []
        private(set) var came: Set<String> = []
        func comes(_ id: String) { rows.insert(id); came.insert(id) }
        func goes(_ id: String) { rows.remove(id) }
        /// Since the last jump.
        var touched = false
        func forget() { came = []; touched = false }
        func showed(_ id: String) -> Bool { rows.contains(id) || came.contains(id) }
    }

    /// Scrolls to a row, and again until it has been seen: asked of a list that has just got its verses, one far
    /// down was passed over in silence, and the mushaf opened at the top of al-Baqara with «صفحة ٤٨» over it
    /// (24 Dec 2026). Once it has shown, the finger may take the page anywhere.
    private func bring(_ id: String, with proxy: ScrollViewProxy) async {
        // A list knows its top, its middle and its bottom, and takes any point between for the middle: «a little below
        // the top» opened al-Baqara 282 halfway through (24 Dec 2026). `Item.start` leaves the gap instead. What else is
        // gone to is a page's end, or the very top of the list (`Item.top`), which as a middle is the page at rest.
        let place: UnitPoint = id.hasPrefix("s") ? .top : .center
        let still = reduceMotion || sight.rows.isEmpty
        sight.forget()
        await Task.yield()
        var transaction = Transaction(animation: still ? nil : .easeInOut(duration: 0.3))
        transaction.disablesAnimations = still
        withTransaction(transaction) { proxy.scrollTo(id, anchor: place) }
        // Until then the list only guesses how tall its rows are: once more when it has shown, unless a finger has
        // taken the page.
        var shown = 0, wait = still ? 0.05 : 0.4
        for _ in 0..<16 where shown < 2 {
            try? await Task.sleep(for: .seconds(wait))
            if Task.isCancelled || sight.touched { return }
            proxy.scrollTo(id, anchor: place)
            if sight.showed(id) { shown += 1 }
            wait = 0.12
        }
    }

    private enum Item: Identifiable {
        /// The head of every list, a point tall, for going to whatever comes first. The first verse itself, put in the
        /// middle, opened partway through when it was taller than the page.
        case top
        case basmala(Int)
        /// Over the verse gone to, and scrolled to in its place: the room that keeps its first line clear of the soft
        /// edge under the card.
        case start(VerseRef)
        case page(Int)
        case verse(VerseRef)
        case pageEnd(PageEnd)
        case done(Int, String)
        case next(Int)

        var id: String {
            switch self {
            case .top: return "top"
            case .basmala(let s): return "b\(s)"
            case .start(let r): return "s\(r.sura):\(r.aya)"
            case .page(let p): return "p\(p)"
            case .verse(let r): return "v\(r.sura):\(r.aya)"
            case .pageEnd(let e): return "e\(e.page)"
            case .done(let s, _): return "d\(s)"
            case .next(let s): return "n\(s)"
            }
        }

        /// Room only, with nothing in it.
        var isMark: Bool {
            switch self {
            case .top, .start: return true
            default: return false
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
        var out: [Item] = showsBasmala(section) ? [.top, .basmala(s)] : [.top]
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
            if ref == opened { out.append(.start(ref)) }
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
        let reading = basmalaCurrent ? nil : section.current(from: anchor)
        ReaderStage(focus: focus) {
            ReaderHeader(at: reading ?? anchor, night: night, openFamily: openFamily,
                         openIndex: { showIndex = true }, openSettings: { openSettings([sura]) },
                         undo: model.canUndo(marks) ? undoLast : nil, light: focus.light)
        } words: {
            ScrollViewReader { proxy in
                List {
                    ForEach(items(for: section)) { item in
                        row(item, reading: reading, basmalaCurrent: basmalaCurrent)
                            .onAppear { sight.comes(item.id) }
                            .onDisappear { sight.goes(item.id) }
                            .listRowInsets(item.isMark ? EdgeInsets() : EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
                .environment(\.defaultMinListRowHeight, 1)
                .readsUnder(focus, night: night)
                .onScrollPhaseChange { _, phase in if phase == .tracking || phase == .interacting { sight.touched = true } }
                .task(id: scrollTarget) {
                    guard let id = scrollTarget else { return }
                    await bring(id, with: proxy)
                    // Not one asked for as this one ended.
                    if !Task.isCancelled, scrollTarget == id { scrollTarget = nil }
                }
            }
        }
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            jump(to: model.readerPage)
        }
        .onChange(of: model.readerJump) { _, _ in jump(to: model.readerPage) }
        .onChange(of: reading) { _, new in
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
                land()
            }
            .presentationDetents([.large])
            .paperSheet()
        }
        .task {
            if ScreenshotMode.screen?.hasPrefix("reader-index") == true { showIndex = true }
            if ScreenshotMode.screen == "reader-pageend" {
                // Down to where this page ends, once the opening scroll has settled.
                try? await Task.sleep(for: .milliseconds(1200))
                scrollTarget = "e\(model.readerPage)"
            }
        }
    }

    // MARK: Rows

    @ViewBuilder private func row(_ item: Item, reading: VerseRef?, basmalaCurrent: Bool) -> some View {
        switch item {
        case .basmala(let s):
            let first = VerseRef(s, 1)
            readingRow(basmala: true, text: model.quran.displayParts(first).basmala ?? "",
                       current: basmalaCurrent, start: first) {
                _ = basmalaRead.insert(s)
                land()
            }
        case .top, .start:
            Color.clear.frame(height: item.id == Item.top.id ? 1 : 24).accessibilityHidden(true)
        case .page(let p):
            PageDivider(page: p, night: night)
                .contentShape(Rectangle())
                .onTapGesture(perform: focus.toggle)
        case .verse(let ref):
            let part = model.readerPart, isReading = ref == reading
            readingRow(basmala: false, text: model.quran.displayParts(ref).body,
                       current: isReading, start: ref) {
                // The card leaves before its verse is marked: by then the reader may be somewhere else.
                guard model.readerPart == part, !model.readerMarks.contains(ref) else { return }
                keep(model.marking([ref], on: model.quran.page(of: ref)) { model.toggleVerse(ref) })
                // One further down leaves the reading where it was.
                if sura == ref.sura, isReading { anchor = ref; land() }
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
            // Read verses leave the list, so a finished sura has this page to itself: what is done, the way on, and
            // the way back into it.
            VStack(spacing: 22) {
                SuraDone(text: text, ink: ink)
                    .accessibilityFocused($heard, equals: item.id)
                // An-Nas, or a part's last sura: nothing to go on to.
                if s >= model.readerSuras.upperBound { afterSura(s, next: nil) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 64).padding(.bottom, 22)
            .contentShape(Rectangle())
            .onTapGesture(perform: focus.toggle)        // the page is touched here, with no verse left to touch
        case .next(let s):
            if reading == nil, !basmalaCurrent {
                VStack(spacing: 0) {
                    afterSura(sura, next: s)
                    // The rest of the page, for the same touch.
                    Color.clear.frame(height: 200).contentShape(Rectangle())
                        .onTapGesture(perform: focus.toggle)
                        .accessibilityHidden(true)
                }
            } else {
                NextSuraRow(name: model.quran.sura(s).name, night: night) { goToSura(s); land() }
            }
        }
    }

    /// The ways on from a finished sura: back to the khatmah if it was left for this one (al-Kahf on a Friday), else
    /// to the next sura; and once more through this one.
    @ViewBuilder private func afterSura(_ s: Int, next: Int?) -> some View {
        let left = model.leftPlace
        VStack(spacing: 12) {
            if let left {
                Button(Copy.Reader.backTo(model.quran.headerSura(ofPage: left).name)) { model.returnToLeftPlace() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            if let next {
                let on = Button(Copy.Reader.onTo(model.quran.sura(next).name)) { goToSura(next); land() }
                if left == nil { on.buttonStyle(PrimaryButtonStyle()) } else { on.buttonStyle(SecondaryButtonStyle()) }
            }
            // Under two buttons already, a quiet one.
            if left != nil, next != nil { readAgain(s).buttonStyle(QuietButtonStyle()) } else { readAgain(s).buttonStyle(SecondaryButtonStyle()) }
        }
    }

    /// Not a part read for the house: that is given back from the family's page.
    @ViewBuilder private func readAgain(_ s: Int) -> some View {
        if model.readerPart == nil {
            Button(Copy.Reader.readAgain) {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                    basmalaRead.remove(s)
                    model.readAgain(sura: s)
                }
                goToSura(s)
                land()
            }
        }
    }

    /// Recheck ownership at activation too: a sync can arrive during a swipe.
    @ViewBuilder private func readingRow(basmala: Bool, text: String, current: Bool, start: VerseRef,
                                         mark: @escaping () -> Void) -> some View {
        let markRead: () -> Void = {
            guard model.readerPartChange == nil else { return }
            var transaction = Transaction(animation: reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85))
            transaction.disablesAnimations = reduceMotion
            withTransaction(transaction, mark)
            marked += 1
        }
        let select: () -> Void = {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                // The basmala and verse 1 share an anchor. Selecting verse 1 skips the
                // introduction without recording a verse.
                if !basmala, start.aya == 1 { basmalaRead.insert(start.sura) }
                anchor = start
            }
            land()
        }
        let card = VerseCard(ref: basmala ? nil : start, text: text, current: current, night: night,
                             fontSize: model.look.fontSize,
                             teaches: ScreenshotMode.screen.map { $0 == "reader-teach" } ?? (marked < VerseCard.learnedAfter),
                             tap: focus.toggle, select: select,
                             markRead: current && model.readerPartChange == nil ? markRead : nil,
                             swipe: model.readerPartChange == nil ? markRead : nil)
        if basmala {
            card.accessibilityFocused($heard, equals: Item.basmala(start.sura).id)
        } else {
            card.accessibilityFocused($heard, equals: Item.verse(start).id)
                .contextMenu {
                    VerseMenu(ref: start, sura: model.quran.sura(start.sura).name, text: text, start: current ? nil : select,
                              markRead: model.readerPartChange == nil ? markRead : nil)
                }
        }
    }

    private func keep(_ marked: AppModel.Marked) {
        switch marked {
        case .mark(let mark): marks.append(mark)
        case .nothing: break
        case .khatmah: marks = []
        }
    }

    /// A card marked read leaves the list, and VoiceOver's place left with it, at every verse. It goes on to the
    /// card that has come forward, to the sura's end, or to `row` (what «تراجُع» brought back).
    private func land(on row: Item? = nil) {
        VoiceOver.later {
            // A finished khatmah has a page of its own, which takes the focus itself.
            guard !model.khatmahJustDone else { return }
            let section = ReaderSection(sura, model: model)
            let next: Item
            if let row {
                next = row
            } else if showsBasmala(section), anchor.aya == 1 {
                next = .basmala(sura)
            } else if let ref = section.current(from: anchor) {
                next = .verse(ref)
            } else {
                next = .done(sura, section.doneText)
            }
            heard = next.id
        }
    }

    /// Takes back the last verse marked here (or the whole page marked at once) and returns to it.
    private func undoLast() {
        guard model.canUndo(marks), let last = marks.popLast(), let first = last.verses.first else { return }
        var stays = false
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
            model.undo(last)
            // A verse swiped ahead of the place goes back ahead of it: the place itself stays (it jumped to
            // that verse and left the ones before it unread).
            stays = first.sura == sura && anchor < first
            if first.sura != sura { sura = first.sura }
            if !stays { anchor = first }
        }
        if !stays { scroll(to: first) }
        land(on: .verse(first))
    }

    /// The whole page at once: its cards go and the next page's first verse comes to the top.
    private func markPageEnd(_ end: PageEnd) {
        guard model.readerPartChange == nil, let last = end.refs.last else { return }
        var transaction = Transaction(animation: reduceMotion ? nil : .easeInOut(duration: 0.35))
        transaction.disablesAnimations = reduceMotion
        withTransaction(transaction) {
            basmalaRead.insert(last.sura)
            keep(model.marking(end.refs, on: end.page) { model.markVerses(end.refs, on: end.page) })
            anchor = last
        }
        pagesMarked += 1
        let section = ReaderSection(sura, model: model)
        scroll(to: section.current(from: last))
        land()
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
        scroll(to: section.current(from: start))
    }

    private func goToSura(_ s: Int) {
        let section = ReaderSection(s, model: model)
        guard let first = section.first else { return }
        sura = s
        anchor = first
        model.readerPage = model.quran.page(of: first)
        scroll(to: nil)
    }

    /// A verse to read from (a juz's opening), or the first unread one after it.
    private func go(to ref: VerseRef) {
        guard ref.aya > 1 else { return goToSura(ref.sura) }
        sura = ref.sura
        anchor = ref
        model.readerPage = model.quran.page(of: ref)
        scroll(to: ReaderSection(ref.sura, model: model).current(from: ref))
    }

    /// To a verse still to read, or to the top of its sura's page: for the first of them, with the basmala over it if it
    /// has one, and for a sura with none left. The card, where the place is named, and the tab bar come along.
    private func scroll(to verse: VerseRef?) {
        focus.show()
        let further = verse.flatMap { ReaderSection($0.sura, model: model).unread.first == $0 ? nil : $0 }
        opened = further
        scrollTarget = (further.map(Item.start) ?? .top).id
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

/// One verse on a card, set as on a page of the mushaf: the whole width, and its number in the mushaf's own
/// marker after its last word. The current verse is in full ink; the ones after it wait, a little dimmed.
/// Marking one read is a swipe to either side (`SwipeToRead`), or its menu when held down. Until the swipe is
/// known a line under the current one says so, and the card slides a little now and then to show the tick.
///
/// The number stood in a yellow disc in a column of its own, which left a strip empty from top to bottom and
/// the words crowded into the rest (owner, 24 Dec 2026: "the card has a weird design").
///
/// `ref` nil is the basmala card: centred, with no number; a press anywhere on it moves on.
struct VerseCard: View {
    /// How many verses someone marks before the card stops showing how.
    static let learnedAfter = 3
    static let learnedKey = "versesMarkedByHand"

    /// Only the UIKit words need it; `Typo.quran` scales the basmala by itself.
    @ScaledMetric(relativeTo: .body) private var bodyScale: CGFloat = 1
    let ref: VerseRef?
    let text: String
    let current: Bool
    let night: Bool
    let fontSize: Double
    /// Show the gesture on the current verse.
    var teaches = false
    /// Say it in words too (onboarding's step already does, in its subtitle).
    var saysHow = true
    /// A finger's tap in the mushaf: the page's own (`ReadingFocus`). Nil (setup), it chooses a verse still waiting.
    var tap: (() -> Void)? = nil
    /// Start reading here: VoiceOver's double tap on a verse still waiting, and its menu's.
    let select: () -> Void
    /// Set on the current verse only: what VoiceOver's double tap does, and a press on the basmala.
    let markRead: (() -> Void)?
    /// Swiping, on any verse in sight: on one still waiting it only moved the reading there, and felt like a
    /// swipe that hadn't worked (23 Dec 2026).
    let swipe: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            touchable
                .modifier(SwipeToRead(commit: swipe, teaches: teaches && markRead != nil))
            if teaches && saysHow && markRead != nil {
                Text(Copy.Reader.swipeHow).font(Typo.captionBold)
                    .foregroundStyle((night ? Color(Palette.pageNightInk) : Palette.ink).opacity(0.75))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
                    // The swipe it teaches is VoiceOver's own; the card says what a double tap does.
                    .accessibilityHidden(true)
            }
        }
    }

    /// Taps, not buttons: a button under the finger took a sideways drag for a press.
    @ViewBuilder private var touchable: some View {
        if let markRead {
            Group {
                if ref == nil { face.onTapGesture(perform: markRead) } else { face.onTapGesture { tap?() } }
            }
            // The card's own action, so a double tap marks it; it was one of the rotor's, a flick and a double
            // tap more at every verse. A finger has the swipe, and the menu.
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, markRead)
            .accessibilityHint(ref == nil ? Copy.Reader.basmalaHint : Copy.Reader.markVerseHint)
        } else if current {
            // Still readable after reassignment, with no invitation to mark it.
            face.onTapGesture { tap?() }
        } else {
            face.onTapGesture(perform: tap ?? select)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, select)
                // The card's own action starts here; a named action said it twice (r42).
                .accessibilityHint(Copy.Reader.startHere)
        }
    }

    private var face: some View {
        let fill = night ? Palette.plainCardNight : Color(hex: 0xFFFCF5)
        return Group {
            if let ref {
                QuranVersesText(refs: [ref], size: CGFloat(fontSize) * bodyScale, night: night)
            } else {
                Text(text)
                    .font(Typo.quran(fontSize))
                    .foregroundStyle(night ? Color(Palette.pageNightInk) : Color(Palette.pageInk))
                    .lineSpacing(fontSize * 0.3)
                    .multilineTextAlignment(.center)
                    // Every word, always: offered less height, SwiftUI ended a verse with «…» (setup, on the
                    // owner's phone, 23 Dec 2026).
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
        }
        .opacity(current ? 1 : 0.84)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .frosted(radius: 22, tint: fill)
        // A solid card on the reader's own page, paper or night whatever the app's theme (its fill
        // is opaque so the night page never shows a white card under it): it holds the Quran.
        // Read, not pressed; the current verse is told by its full ink, never a
        // yellow outline (owner, 18 Dec 2026: "idk whats with you and the yellow outline on the cards").
        .contentShape(Rectangle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ref.map { Copy.Reader.spokenVerse($0.aya, text) } ?? text))
        .accessibilityValue(current && ref != nil ? Copy.Reader.currentVerse : "")
        .accessibilityInputLabels(Copy.Reader.voiceNames(ref?.aya, reading: markRead != nil))
    }
}

/// Held down, a verse can be marked read by a thumb that would rather not swipe, and copied or sent, exactly
/// as written and with its place («﴿…﴾ [الكهف: ١٠]», as verses are quoted in Arabic).
private struct VerseMenu: View {
    let ref: VerseRef
    let sura: String
    let text: String
    /// Nil on the verse being read.
    let start: (() -> Void)?
    let markRead: (() -> Void)?

    var body: some View {
        if let markRead {
            Button(action: markRead) { Label(Copy.Reader.markVerse, systemImage: "checkmark") }
        }
        if let start {
            Button(action: start) { Label(Copy.Reader.readFromHere, systemImage: "book") }
        }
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

/// A sura read to its end, in the words and the large tick of a prayer just marked.
private struct SuraDone: View {
    let text: String
    let ink: Color
    @State private var seen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            ListCheck(kind: .done, size: 40)
                .symbolEffect(.bounce, options: .nonRepeating, value: seen)
            Text(text).font(Typo.display(26)).foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .onAppear { if !reduceMotion { seen = true } }
    }
}

/// Under a sura's last verses: on to the next one, without waiting for them.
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
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(night ? Color(hex: 0x37322E) : Color(hex: 0xF6E0B0)))
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 10)
    }
}

/// The verses already read of the sura open in the reader (a mushaf page can hold several); swipe one, or press
/// its arrow, to put it back.
struct ReadVersesSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// The verse VoiceOver goes on to when a row leaves.
    @AccessibilityFocusState private var heard: VerseRef?
    let suras: [Int]

    var body: some View {
        let quran = model.quran
        let sections = suras.map { ReaderSection($0, model: model) }
        let any = sections.contains { !$0.read.isEmpty }
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: Copy.Reader.readTitle, subtitle: typeSize.isAccessibilitySize ? nil : Copy.Reader.readHint)
                .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 8)
            List {
                if typeSize.isAccessibilitySize {
                    // Scroll the summary with the verses so it can't crowd out the undo actions.
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(sections, id: \.sura) { section in
                            Text(section.summary).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        }
                        if any {
                            Text(Copy.Reader.readHint).font(Typo.caption).foregroundStyle(Palette.inkSoft)
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(sections, id: \.sura) { section in
                    // One sura needs no name over it: it is the one being read.
                    if sections.count > 1, !section.read.isEmpty {
                        Text(Copy.Reader.sura(quran.sura(section.sura).name)).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                            .listRowBackground(Color.clear)
                            .accessibilityAddTraits(.isHeader)
                    }
                    ForEach(section.read, id: \.self) { ref in
                        row(ref)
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
            Text(ref.aya.ar)
                .font(Typo.display(12))
                .lineLimit(1).minimumScaleFactor(0.5)      // a fixed 30 pt disc
                .foregroundStyle(Palette.ink)       // soft fills carry ink (cream at night)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Palette.palmSoft))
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
