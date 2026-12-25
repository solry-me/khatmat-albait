import SwiftUI
import WirdCore

/// The mushaf one verse per card, read in order: the verse being read stands clear, and the few after it wait, dimmed
/// (owner, 25 Dec 2026: "you shouldnt be able to read the card your not on"). Swiping it sends it off the screen
/// (it's read), the next one comes up, and a slot where it stood brings it back (`BackSlot`). The first few times the
/// card shows the gesture itself (`VerseCard.teaches`): there is no button under it (owner, 23 Dec 2026: "i though we had
/// a swipe gesture"). A page counts toward today once all its verses are read; whoever would rather scroll through
/// whole pages has the other layout. The reader's settings list every verse read.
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
    @State private var hand = ScrollHand()
    @State private var showIndex = false
    @State private var didAppear = false
    /// Suras whose basmala card has been dismissed this session (it isn't a numbered verse,
    /// so it isn't saved; it disappears for good once verse 1 is read).
    @State private var basmalaRead: Set<Int> = []
    /// Verses marked with a swipe or a press so far, on this phone: after three the gesture is known.
    @AppStorage(VerseCard.learnedKey) private var marked = 0
    /// What was done here since the mushaf opened, latest last: the slot takes back one step at a time.
    @State private var trail: [Step] = []
    /// The card just brought back, which comes in from the side it left by.
    @State private var returning: String?
    /// The row VoiceOver is sent to (`land`).
    @AccessibilityFocusState private var heard: String?

    /// How many verses wait in sight under the one being read.
    private static let waiting = 3

    /// One thing that moved the reading on.
    private enum Step {
        case marked(AppModel.ReadingMark)
        case basmala(Int)
        /// Reading went on from a verse further down: the one left behind isn't read.
        case left(VerseRef)

        var sura: Int? {
            switch self {
            case .marked(let mark): return mark.verses.first?.sura
            case .basmala(let s): return s
            case .left(let ref): return ref.sura
            }
        }
    }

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
    /// until it's dismissed or verse 1 is read.
    private func showsBasmala(_ section: ReaderSection) -> Bool {
        guard anchor.aya == 1, let first = section.unread.first, first.aya == 1 else { return false }
        return !basmalaRead.contains(first.sura) && model.quran.displayParts(first).basmala != nil
    }

    /// The card being read and the few after it, limited to the assigned part when reading for the family. (The whole
    /// sura was one list, which opened at its top and had to be scrolled to the verse: the card said page 16 over the
    /// verses of page 11 until it got there; owner's recording, 25 Dec 2026.)
    private func items(for section: ReaderSection) -> [Item] {
        let s = section.sura
        var out: [Item] = [], ends = section.unread.isEmpty
        if ends {
            out.append(.done(s, section.doneText))
        } else if let reading = section.current(from: anchor) {
            let basmala = showsBasmala(section), rest = section.unread.drop { $0 < reading }
            if basmala { out.append(.basmala(s)) }
            let shown = rest.prefix(basmala ? Self.waiting : Self.waiting + 1)
            var page: Int?
            for ref in shown {
                let on = model.quran.page(of: ref)
                if let page, page != on { out.append(.page(on)) }
                page = on
                out.append(.verse(ref))
            }
            ends = shown.count == rest.count
        }
        if ends, s < model.readerSuras.upperBound { out.append(.next(s + 1)) }
        return out
    }

    private var ink: Color { night ? Color(Palette.pageNightInk) : Palette.ink }

    var body: some View {
        let section = ReaderSection(sura, model: model)
        // The basmala card is read first when reading starts at the top of the sura.
        let basmalaCurrent = showsBasmala(section)
        let reading = basmalaCurrent ? nil : section.current(from: anchor)
        ReaderStage(focus: focus) {
            ReaderHeader(at: reading ?? anchor, night: night, openFamily: openFamily,
                         openIndex: { showIndex = true }, openSettings: { openSettings([sura]) }, light: focus.light)
        } words: {
            ScrollView(.vertical) {
                VStack(spacing: 12) {
                    if let back = back(section) {
                        BackSlot(name: back.name, label: back.label, read: back.read, night: night, act: back.act).transition(.inTurn)
                    }
                    ForEach(items(for: section)) { item in
                        // One brought back slides in whole, over those that make room for it.
                        row(item, reading: reading, basmalaCurrent: basmalaCurrent)
                            .zIndex(item.id == returning ? 1 : 0)
                            .transition(.asymmetric(insertion: item.id == returning ? .identity : .opacity, removal: .inTurn))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                // Tall enough for a short verse to stand under the clock too, when the card is away.
                .frame(minHeight: section.unread.isEmpty ? nil : max(0, focus.screen - 80), alignment: .top)
                .background { Color.clear.contentShape(Rectangle()).onTapGesture(perform: focus.toggle).accessibilityHidden(true) }
                .pullsNoFurther()
                .background(alignment: .top) { ScrollFinder(hand: hand) }
            }
            .scrollIndicators(.hidden)
            .readsUnder(focus, hand: hand, night: night)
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
        .sensoryFeedback(.success, trigger: model.pagesReadToday) { old, new in new > old }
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
        .task { if ScreenshotMode.screen?.contains("-index") == true { showIndex = true } }
        .task {
            // "reader-back": a verse read a moment ago, its slot over the next one.
            guard ScreenshotMode.screen?.contains("-back") == true else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            if let ref = ReaderSection(sura, model: model).current(from: anchor) { markRead(ref) }
        }
    }

    // MARK: Rows

    @ViewBuilder private func row(_ item: Item, reading: VerseRef?, basmalaCurrent: Bool) -> some View {
        switch item {
        case .basmala(let s):
            let first = VerseRef(s, 1)
            readingRow(id: item.id, basmala: true, text: model.quran.displayParts(first).basmala ?? "", current: true, start: first) {
                _ = basmalaRead.insert(s)
                trail.append(.basmala(s))
                land()
            }
        case .page(let p):
            PageDivider(page: p, night: night)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .onTapGesture(perform: focus.toggle)
        case .verse(let ref):
            let part = model.readerPart
            readingRow(id: item.id, basmala: false, text: model.quran.displayParts(ref).body, current: ref == reading, start: ref) {
                // The card leaves before its verse is marked: by then the reader may be somewhere else.
                if model.readerPart == part { markRead(ref) }
            }
        case .done(let s, let text):
            // Read verses are gone, so a finished sura has this page to itself: what is done, the way on, and
            // the way back into it.
            VStack(spacing: 22) {
                SuraDone(text: text, ink: ink)
                    .accessibilityFocused($heard, equals: item.id)
                // An-Nas, or a part's last sura: nothing to go on to.
                if s >= model.readerSuras.upperBound { afterSura(s, next: nil) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 58).padding(.bottom, 16)
        case .next(let s):
            if reading == nil, !basmalaCurrent {
                afterSura(sura, next: s)
            } else {
                NextSuraRow(name: model.quran.sura(s).name, night: night) { goToSura(s); land() }
            }
        }
    }

    private func markRead(_ ref: VerseRef) {
        guard !model.readerMarks.contains(ref) else { return }
        keep(model.marking([ref], on: model.quran.page(of: ref)) { model.toggleVerse(ref) })
        guard sura == ref.sura else { return }
        anchor = ref
        // After a verse taller than the screen the page stands far down it.
        focus.rest()
        land()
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
                    // Its pages stay counted, so nothing of that reading is there to take back.
                    trail.removeAll { $0.sura == s }
                    model.readAgain(sura: s)
                }
                goToSura(s)
                land()
            }
        }
    }

    /// Recheck ownership at activation too: a sync can arrive during a swipe.
    @ViewBuilder private func readingRow(id: String, basmala: Bool, text: String, current: Bool, start: VerseRef,
                                         mark: @escaping () -> Void) -> some View {
        let markRead: () -> Void = {
            guard model.readerPartChange == nil else { return }
            var transaction = Transaction(animation: reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85))
            transaction.disablesAnimations = reduceMotion
            withTransaction(transaction) {
                returning = nil
                mark()
            }
            marked += 1
        }
        let select: () -> Void = {
            withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.9)) {
                // The basmala and verse 1 share an anchor. Selecting verse 1 skips the
                // introduction without recording a verse.
                if showsBasmala(ReaderSection(sura, model: model)) {
                    basmalaRead.insert(sura)
                    trail.append(.basmala(sura))
                } else if let reading = ReaderSection(sura, model: model).current(from: anchor), reading != start {
                    trail.append(.left(reading))
                }
                anchor = start
            }
            focus.rest()
            land()
        }
        let card = VerseCard(ref: basmala ? nil : start, text: text, current: current, night: night,
                             fontSize: model.look.fontSize,
                             teaches: ScreenshotMode.screen.map { $0 == "reader-teach" } ?? (marked < VerseCard.learnedAfter),
                             returns: returning == id, tap: focus.toggle, select: select,
                             markRead: current && model.readerPartChange == nil ? markRead : nil)
        card
            .accessibilityFocused($heard, equals: id)
            // Empty, there is no menu.
            .contextMenu {
                if !current {
                    Button(action: select) { Label(Copy.Reader.readFromHere, systemImage: "book") }
                } else if !basmala {
                    VerseMenu(ref: start, sura: model.quran.sura(start.sura).name, text: text,
                              markRead: model.readerPartChange == nil ? markRead : nil)
                }
            }
    }

    private func keep(_ marked: AppModel.Marked) {
        switch marked {
        case .mark(let mark): trail.append(.marked(mark))
        case .nothing: break
        case .khatmah: trail = []
        }
    }

    /// A card marked read leaves, and VoiceOver's place left with it, at every verse. It goes on to the card that has
    /// come forward (the one just brought back, too), or to the sura's end.
    private func land() {
        VoiceOver.later {
            // A finished khatmah has a page of its own, which takes the focus itself.
            guard !model.khatmahJustDone else { return }
            let section = ReaderSection(sura, model: model)
            if showsBasmala(section) {
                heard = Item.basmala(sura).id
            } else if let ref = section.current(from: anchor) {
                heard = Item.verse(ref).id
            } else {
                heard = Item.done(sura, "").id
            }
        }
    }

    // MARK: The way back

    /// What the slot leads back to: the last thing done here that still stands. (A verse can be put back from the list of
    /// those read, too, or a sura begun anew.)
    private func back(_ section: ReaderSection) -> (name: String, label: String, read: Bool, act: () -> Void)? {
        guard model.readerPartChange == nil else { return nil }
        let read = model.readerMarks
        for (i, step) in trail.enumerated().reversed() {
            switch step {
            case .marked(let mark):
                guard model.canUndo([mark]), let ref = mark.verses.first, read.contains(ref) else { continue }
                return (name(ref), Copy.Reader.unmarkAya(ref.aya), true, {
                    bringBack(Item.verse(ref).id, to: i) { model.undo(mark); sura = ref.sura; anchor = ref }
                })
            case .basmala(let s):
                let first = VerseRef(s, 1)
                guard s == sura, basmalaRead.contains(s), !read.contains(first) else { continue }
                return (Copy.Reader.basmala, Copy.Reader.unmarkBasmala, false, {
                    bringBack(Item.basmala(s).id, to: i) { _ = basmalaRead.remove(s); anchor = first }
                })
            case .left(let ref):
                guard !read.contains(ref) else { continue }
                return (name(ref), Copy.Reader.backToAya(ref.aya), false, {
                    bringBack(Item.verse(ref).id, to: i) { sura = ref.sura; anchor = ref }
                })
            }
        }
        return nil
    }

    private func name(_ ref: VerseRef) -> String {
        Copy.Reader.aya(ref.aya, of: ref.sura == sura ? nil : model.quran.sura(ref.sura).name)
    }

    /// The card comes back, to be read, and the trail is as it was before it left.
    private func bringBack(_ id: String, to step: Int, _ change: () -> Void) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
            returning = id
            trail.removeSubrange(step...)
            change()
        }
        focus.rest()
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
        open(start)
    }

    private func goToSura(_ s: Int) {
        guard let first = ReaderSection(s, model: model).first else { return }
        model.readerPage = model.quran.page(of: first)
        open(first)
    }

    /// A verse to read from (a juz's opening), or the first unread one after it.
    private func go(to ref: VerseRef) {
        guard ref.aya > 1 else { return goToSura(ref.sura) }
        model.readerPage = model.quran.page(of: ref)
        open(ref)
    }

    /// Reading goes on from `ref`, at the top of the page, with the card, where the place is named, and the tab bar.
    private func open(_ ref: VerseRef) {
        returning = nil
        sura = ref.sura
        anchor = ref
        focus.show()
        focus.rest(animated: false)
    }
}

/// Where the card just read stood: what it was, and the press that brings it back (owner, 25 Dec 2026: "replace the
/// swiped cards position with a placeholder that can be clicked to rereive that card"; it was a button in the green
/// card, far from the thumb). Hollow, the page's own colour a shade deeper: a place left empty, not one more card. A
/// verse passed over to read from a later one leaves one too, without the tick: it isn't read.
struct BackSlot: View {
    let name: String
    /// For VoiceOver, all of it: what is taken back.
    let label: String
    var read = true
    let night: Bool
    let act: () -> Void

    var body: some View {
        let ink = night ? Color(Palette.pageNightInk) : Palette.ink
        Button(action: act) {
            HStack(spacing: 8) {
                if read { ListCheck(kind: .done) }
                Text(name).font(Typo.ui(15)).foregroundStyle(ink.opacity(0.8)).contentTransition(.numericText())
                Spacer(minLength: 12)
                Image(systemName: "arrow.uturn.backward").font(.system(size: 14, weight: .bold)).foregroundStyle(ink)
                Text(read ? Copy.Reader.unmarkVerse : Copy.Reader.backHome).font(Typo.ui(15, .bold)).foregroundStyle(ink)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 46)
            .background(Palette.well, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityLabel(label)
        .accessibilityInputLabels([read ? Copy.Reader.unmarkVerse : Copy.Reader.backHome])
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
/// marker after its last word. The one being read is clear; the ones after it are dimmed until their turn.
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
    /// Brought back: it comes in from the side.
    var returns = false
    /// A finger's tap in the mushaf: the page's own (`ReadingFocus`), whichever card it lands on. (It went on to the
    /// verse under it, and whoever only wanted the bars back had passed over two.) Nil (setup), it chooses a verse.
    var tap: (() -> Void)? = nil
    /// Reading goes on from here: a waiting verse's menu, and VoiceOver's double tap on it.
    let select: () -> Void
    /// Set on the current verse only: the swipe, what VoiceOver's double tap does, and a press on the basmala.
    let markRead: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(spacing: 8) {
            touchable
                .modifier(SwipeToRead(commit: markRead, teaches: teaches && markRead != nil, returns: returns))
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

    /// Taps, not buttons: a button under the finger took a sideways drag for a press. One view whichever verse it is, so
    /// that a card's turn brings its words into focus instead of laying them out anew.
    private var touchable: some View {
        let marks = markRead != nil
        return face
            .onTapGesture {
                if ref == nil, let markRead { markRead() } else if let tap { tap() } else if !current { select() }
            }
            // The card's own action, so a double tap marks it; it was one of the rotor's, a flick and a double
            // tap more at every verse. A finger has the swipe, and the menu. Still readable after reassignment, with
            // no invitation to mark it.
            .accessibilityAddTraits(marks || !current ? .isButton : [])
            .accessibilityAction(.default) { if !current { select() } else { markRead?() } }
            // On one still waiting the action starts here; a named action said it twice (r42).
            .accessibilityHint(!current ? Copy.Reader.startHere : !marks ? "" : ref == nil ? Copy.Reader.basmalaHint : Copy.Reader.markVerseHint)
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
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .frosted(radius: 22, tint: fill)
        // Waiting, the whole card steps back into the page, words and paper together. (They were out of focus for a
        // morning: owner, 25 Dec 2026, "don't blur the verse just reduce their brightness".)
        .opacity(current ? 1 : contrast == .increased ? 0.62 : 0.4)
        // A solid card on the reader's own page, paper or night whatever the app's theme (its fill
        // is opaque so the night page never shows a white card under it): it holds the Quran.
        // The current verse is told by the others being dimmed, never by a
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
    let markRead: (() -> Void)?

    var body: some View {
        if let markRead {
            Button(action: markRead) { Label(Copy.Reader.markVerse, systemImage: "checkmark") }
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
