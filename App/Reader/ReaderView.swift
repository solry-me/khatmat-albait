import SwiftUI
import WirdCore

/// The Mushaf tab: verse cards by default (swipe to mark read), or whole mushaf pages, chosen in
/// the reader settings.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    /// «العودة إلى العائلة»: the house this part belongs to.
    var openFamily: () -> Void = {}
    @State private var showSettings = false
    /// The suras open in the reader when its settings were opened: their read verses are the ones listed.
    @State private var suras: [Int] = []

    @State private var focus = ReadingFocus()
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var night: Bool { model.isMushafNight }

    /// Not on a day of rest, which has no goal to have reached.
    private var dayDone: Bool { model.isWirdDone && !model.isPausedToday }

    var body: some View {
        Group {
            switch model.look.layout {
            case .verses: VerseReader(night: night, focus: focus, openFamily: openFamily, openSettings: openSettings)
            case .pages: PageReader(night: night, focus: focus, openFamily: openFamily, openSettings: openSettings)
            }
        }
        .toolbarVisibility(focus.on ? .hidden : .visible, for: .tabBar)
        // iOS's own bar at the foot lay across a line of the Quran; it comes back at a touch.
        .persistentSystemOverlays(focus.on ? .hidden : .automatic)
        // Opened somewhere else, or with something to say: the card is where that is read.
        .onChange(of: model.readerJump) { _, _ in focus.show() }
        .onChange(of: model.readerPartChange) { _, change in if change != nil { focus.show() } }
        .onChange(of: model.look.layout) { _, _ in focus.show() }
        .onChange(of: voiceOver) { _, on in if on { focus.show() } }
        // Today's reading done is felt, said and shown on the card, and nothing stands in the way of reading on.
        .sensoryFeedback(.success, trigger: dayDone) { _, now in now }
        .onChange(of: dayDone) { _, now in
            guard now else { return }
            focus.dayDone()
            VoiceOver.say(Copy.Home.wirdDone, first: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.switchControlStatusDidChangeNotification)) { _ in
            if UIAccessibility.isSwitchControlRunning { focus.show() }
        }
        .onDisappear { focus.show() }
        // A sync may move the open part to someone else or finish the household's khatmah. The
        // page stays where it is (it used to jump to the personal bookmark, an unrelated passage:
        // r36 #4); the reader says what changed and offers the way back (FamilyPartNotice).
        .id(model.readerPart)
        .modifier(StaysAwake(activity: [model.readerPage, model.readerMarks.count, model.readerJump]))
        .plainPage(dark: night)
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet(suras: suras).paperSheet() }
        .onChange(of: Smoothness.Hand.shared.readerSettings) { _, open in showSettings = open }
        .task {
            // "reader-focus", "reader-dark-pages-focus": the words alone, once the page has been scrolled to its place.
            guard ScreenshotMode.screen?.contains("-focus") == true else { return }
            try? await Task.sleep(for: .milliseconds(2600))
            focus.toggle()
        }
        .task { if let screen = ScreenshotMode.screen, screen.hasPrefix("reader"), screen.contains("-settings") || screen == "reader-verses" { showSettings = true } }
    }

    private func openSettings(_ suras: [Int]) {
        self.suras = suras
        showSettings = true
    }
}

/// The mushaf, page by page. A page counts as read when the reader comes to its foot and pulls up (or taps there),
/// which brings up the next; pulled down at its top, the page before comes back, at its foot. The pages hang from one
/// another as one long sheet (`PageSheet`). (They also turned sideways, and counted if twenty seconds had gone by; owner,
/// 24 Dec 2026: "remove the left-right slide gesture".)
struct PageReader: View {
    @Environment(AppModel.self) private var model
    let night: Bool
    let focus: ReadingFocus
    var openFamily: () -> Void = {}
    var openSettings: ([Int]) -> Void
    @State private var showIndex = false
    @State private var sheet = PageSheet()
    /// The pages either side, laid out unseen while this one is read, so that nothing waits for them when they are pulled.
    @State private var near: Set<Int> = []
    /// The pages that show beside the one being read: a neighbour being pulled in, or the one on its way out.
    @State private var seen: Set<Int> = []
    @State private var turning: Task<Void, Never>?
    /// The page being turned to. Any other that opens meanwhile wins.
    @State private var heading: Int?
    /// The page «تراجُع» goes back to.
    @State private var takenBack: Int?
    /// Pages marked here since the mushaf opened, latest last.
    @State private var marks: [AppModel.ReadingMark] = []
    /// Pages turned by a press, for VoiceOver (`ReaderHeader.turned`).
    @State private var turned = 0

    var body: some View {
        let page = model.readerPage
        ReaderStage(focus: focus) {
            ReaderHeader(at: model.readerVerses(onPage: page).first ?? model.quran.firstVerse(onPage: page), night: night,
                         openFamily: openFamily, openIndex: { showIndex = true },
                         openSettings: { openSettings(Set(model.readerVerses(onPage: page).map(\.sura)).sorted()) },
                         undo: model.canUndo(marks) ? undoLast : nil, turned: turned, light: focus.light)
        } words: {
            ZStack {
                ForEach(near.union(seen).union([page]).sorted(), id: \.self) { p in
                    MushafPage(page: p, night: night, fontSize: model.look.fontSize,
                               isRead: isRead(p), canMark: model.readerPartChange == nil,
                               next: after(p), before: before(p),
                               focus: focus, inView: p == page, sheet: sheet,
                               finish: { finish(p) }, back: { if let before = before(p) { turn(to: before) } })
                        .opacity(p == page || seen.contains(p) ? 1 : 0)
                        // The later page over the foot of the one before it, whichever way they go.
                        .zIndex(Double(p))
                        .allowsHitTesting(p == page)
                        .accessibilityHidden(p != page)
                }
            }
        }
        .sheet(isPresented: $showIndex) {
            ReaderIndexSheet(sura: (model.readerVerses(onPage: page).first ?? model.quran.firstVerse(onPage: page)).sura, page: page) { place in
                switch place {
                case .page(let p): model.readerPage = p
                case .sura(let s): model.readerPage = model.readerVerses(inSura: s).first.map(model.quran.page(of:)) ?? page
                case .juz(let j): model.readerPage = model.quran.page(of: model.quran.firstVerse(ofJuz: j))
                }
                turned += 1
            }
            .presentationDetents([.large])
            .paperSheet()
        }
        .task { if ScreenshotMode.screen == "reader-pages-index" { showIndex = true } }
        .task(id: page) {
            // Once this one stands and is being read, and while nothing moves: laying a page out takes a few frames.
            for (wait, neighbour) in [(700, after(page)), (250, before(page))] {
                try? await Task.sleep(for: .milliseconds(wait))
                while !Task.isCancelled, !sheet.isStill { try? await Task.sleep(for: .milliseconds(120)) }
                guard !Task.isCancelled else { return }
                near = near.filter { abs($0 - page) < 2 }
                if let neighbour { near.insert(neighbour) }
            }
        }
        .onAppear(perform: join)
        .onDisappear {
            settle()
            sheet.forget()
        }
        .onChange(of: focus.screen) { _, _ in join() }
        .onChange(of: page) { _, now in
            // Opened some other way (the index, a reminder, «تراجُع»), it stands there at once, with the card.
            guard now != heading else { return }
            settle()
            focus.show()
            // At its beginning, wherever it was left; one taken back is still at the foot it was turned from.
            if now != takenBack { focus.stand(sheet.hand(of: now)) }
            takenBack = nil
        }
    }

    private func after(_ page: Int) -> Int? { page < model.readerPages.upperBound ? page + 1 : nil }
    private func before(_ page: Int) -> Int? { page > model.readerPages.lowerBound ? page - 1 : nil }

    /// Tells the sheet which page this is, and what may hang from it.
    private func join() {
        let page = model.readerPage
        sheet.before = before(page)
        sheet.next = after(page)
        sheet.screen = focus.screen
        sheet.stand = { focus.stand($0) }
        sheet.prepare = { near.insert($0) }
        sheet.show = { one in withAnimation(.easeOut(duration: 0.18)) { seen = one.map { Set([$0]) } ?? [] } }
        sheet.turn = { to, speed in turn(to: to, speed: speed) }
        sheet.follow(page)
    }

    /// The foot of a page: it is read, and the next one comes up.
    private func finish(_ page: Int) {
        guard heading == nil, page == model.readerPage else { return }
        if let next = after(page) { return turn(to: next) }
        // The last page has no next: its button goes once it's read.
        mark(page)
        turned += 1
    }

    /// To a neighbour: the next one, which counts this one as read, or the one before, which counts nothing. The card and
    /// the tab bar stay as they were: with them away, the new page comes to rest under the clock.
    private func turn(to new: Int, speed: CGFloat = 0) {
        guard heading == nil, abs(new - model.readerPage) == 1 else {
            if !sheet.sliding { sheet.land() }
            return
        }
        heading = new
        focus.turning = true
        guard !sheet.isLaidOut(new) else { return begin(new, speed) }
        // Not yet: turned again at once, or back without a pull.
        near.insert(new)
        turning = Task {
            for _ in 0..<20 where !sheet.isLaidOut(new) { try? await Task.sleep(for: .milliseconds(16)) }
            if !Task.isCancelled { begin(new, 0) }
        }
    }

    private func begin(_ new: Int, _ speed: CGFloat) {
        let old = model.readerPage, hand = sheet.hand(of: new)
        // A page too short to begin under the clock begins under the card.
        if new > old, focus.on, !focus.canStand(hand) { focus.show() }
        let still = UIAccessibility.isReduceMotionEnabled
        sheet.slide(to: new, speed: speed, still: still)
        // The slide is on its way: the rest can take the time it takes.
        focus.take(hand)
        near.insert(old)
        withAnimation(.easeOut(duration: 0.18)) {
            seen = [old, new]
            model.readerPage = new
        }
        join()
        if new > old { mark(old) }
        // Marking it may itself have opened another: Ramadan's khatmah begins at al-Fatiha.
        guard model.readerPage == new else { return settle() }
        turned += 1
        turning = Task {
            try? await Task.sleep(for: .milliseconds(still ? 200 : 560))
            guard !Task.isCancelled else { return }
            sheet.land()
            heading = nil
            turning = nil
            focus.turning = false
            withAnimation(.easeOut(duration: 0.15)) { seen = [] }
        }
    }

    /// Every page in its place, with nothing on its way.
    private func settle() {
        turning?.cancel()
        turning = nil
        heading = nil
        focus.turning = false
        seen = []
        join()
        sheet.land(atOnce: true)
    }

    /// Counted, and every verse of it still marked: one taken back from the list of those read is read with its page.
    private func isRead(_ page: Int) -> Bool {
        model.isReaderPageRead(page) && model.readerVerses(onPage: page).allSatisfy(model.readerMarks.contains)
    }

    private func mark(_ page: Int) {
        guard model.readerPartChange == nil, !isRead(page) else { return }
        switch model.marking(model.readerVerses(onPage: page), on: page, { model.markRead(page: page) }) {
        case .mark(let mark): marks.append(mark)
        case .nothing: break
        case .khatmah: marks = []
        }
    }

    /// The last page marked isn't read after all: back to it.
    private func undoLast() {
        guard model.canUndo(marks), let last = marks.popLast() else { return }
        model.undo(last)
        if model.readerPage != last.page { takenBack = last.page }
        model.readerPage = last.page
        turned += 1
    }
}

/// The family part open in the reader is no longer this reader's: one calm line saying why, and
/// one way back to the family. It takes the place of the progress line, so nothing else moves.
struct FamilyPartNotice: View {
    let change: AppModel.FamilyPartChange
    let ink: Color
    var openFamily: () -> Void

    var body: some View {
        let line = Text(change == .finished ? Copy.Reader.familyFinished : Copy.Reader.partMoved)
            .font(Typo.smallBold).foregroundStyle(ink)
        let back = Button(Copy.Reader.backToFamily, action: openFamily)
            .buttonStyle(SecondaryButtonStyle(height: 36, fullWidth: false))
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                line.fixedSize()
                Spacer(minLength: 8)
                back.fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                line.fixedSize(horizontal: false, vertical: true)
                back
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 44)
    }
}

/// One page of the mushaf on a card like the verses', with nothing drawn around it (it had a double gold
/// rule and a shaded spine; owner, 23 Dec 2026: "Why does the page look like that with the yellow
/// outline"). At its foot, one control turns the page.
struct MushafPage: View {
    @ScaledMetric(relativeTo: .body) private var bodyScale: CGFloat = 1
    let page: Int
    let night: Bool
    let fontSize: Double
    let isRead: Bool
    /// False once the family part open here is no longer this reader's: nothing to mark.
    var canMark = true
    /// The page after this one, if any, and the one before.
    let next: Int?
    let before: Int?
    let focus: ReadingFocus
    /// The page being read, not one leaving or waiting.
    let inView: Bool
    let sheet: PageSheet
    let finish: () -> Void
    let back: () -> Void

    var body: some View {
        let model = QuranPageModel(page: page)
        let ink = Color(night ? Palette.pageNightInk : Palette.pageInk), paper = night ? Palette.plainCardNight : Color(hex: 0xFFFCF5)
        SheetPage(page: page, focus: focus, sheet: sheet, night: night, inView: inView) {
            VStack(spacing: 6) {
                ForEach(model.blocks) { block in
                    switch block {
                    case let .suraHeader(sura, _):
                        SuraHeader(name: sura.name)
                    case let .basmala(text, _):
                        Text(text)
                            .font(Typo.quran(fontSize * 0.92))
                            .foregroundStyle(ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 2)
                    case let .verses(refs):
                        // Scale only the UIKit run. Typo.quran already scales the basmala relative to body.
                        QuranVersesText(refs: refs, size: CGFloat(fontSize) * bodyScale, night: night)
                            .accessibilityRepresentation {
                                VStack {
                                    ForEach(refs, id: \.self) { ref in
                                        Text(verbatim: Copy.Reader.spokenVerse(ref.aya, Quran.shared.displayParts(ref).body))
                                    }
                                }
                            }
                    }
                }
                Text(page.ar).font(Typo.display(15)).foregroundStyle(ink.opacity(0.7))
                    .padding(.top, 6)
                    .accessibilityLabel(Copy.Reader.page(page))
                    .accessibilityValue(isRead ? Copy.Reader.pageRead : "")
                    .modifier(GoesBack(to: before, back: back))
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
            .frosted(radius: 26, tint: paper)
            .contentShape(Rectangle())
            .onTapGesture(perform: focus.toggle)
        } foot: { pull in
            PageFoot(page: page, next: next, isRead: isRead, canMark: canMark, pull: pull,
                     ink: ink, paper: paper, finish: finish)
        }
    }
}

/// For VoiceOver, on the page's number: the way back that a finger has by pulling the page down.
private struct GoesBack: ViewModifier {
    let to: Int?
    let back: () -> Void

    func body(content: Content) -> some View {
        if let to { content.accessibilityAction(named: Copy.Reader.turnsTo(to), back) } else { content }
    }
}

/// At the foot of a page, the next one, its top edge already in sight under this one with the handle iOS puts
/// on what can be pulled up. Pulling it (or pressing it) marks this page read and brings that one up. The
/// handle grows and turns green on the way; past the mark the page itself takes the place of its name, and letting go
/// does it.
///
/// It was an arrow in a circle floating over two lines of text (owner, 24 Dec 2026: "make it look a lil better
/// too"; at night the second line could hardly be seen).
private struct PageFoot: View {
    let page: Int
    let next: Int?
    let isRead: Bool
    let canMark: Bool
    let pull: CGFloat
    let ink: Color
    let paper: Color
    let finish: () -> Void

    private var marks: Bool { canMark && !isRead }

    var body: some View {
        if let next {
            Button(action: finish) { edge(of: next) }
                .buttonStyle(FlatPressStyle())
                .accessibilityLabel(marks ? Copy.Reader.markPage(page) : Copy.Reader.page(next))
                .accessibilityHint(Copy.Reader.turnsTo(next))
        } else if marks {
            // The mushaf's last page (or the part's): nothing under it to pull.
            Button(Copy.Reader.markPage(page), action: finish)
                .buttonStyle(SecondaryButtonStyle(height: 48, fullWidth: false))
                .padding(.top, 6)
        }
    }

    private func edge(of next: Int) -> some View {
        let ready = pull >= 1
        return VStack(spacing: 0) {
            Capsule().fill(ready ? Palette.palmDeep : ink.opacity(0.32))
                .frame(width: 44 + 60 * pull, height: 5)
                .padding(.bottom, 12)
            Text(Copy.Reader.page(next)).font(Typo.display(20)).foregroundStyle(ink)
            Text(hint(ready)).font(Typo.ui(14)).foregroundStyle(ink.opacity(0.85))
                .contentTransition(.identity)       // at once, with the tap that is felt
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .top)
        .background {
            // On down past the end of the page, so pulling it never shows where it stops.
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .fill(paper)
                .shadow(color: Color(hex: 0x5A4220).opacity(0.1), radius: 10, y: -1)
                .padding(.bottom, -700)
        }
        .contentShape(Rectangle())
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: ready)
    }

    private func hint(_ ready: Bool) -> String {
        if ready { return marks ? Copy.Reader.letGoAfter(page) : Copy.Reader.letGo }
        return marks ? Copy.Reader.pullUpAfter(page) : Copy.Reader.pullUp
    }
}

/// A page and its foot in one scroll, for the sheet to hang from its neighbours (`PageSheet`). How far it has been pulled
/// lives here, so the page itself, held as it was made, isn't laid out again for every step of the way.
private struct SheetPage<Page: View, Foot: View>: View {
    private let number: Int
    private let focus: ReadingFocus
    private let sheet: PageSheet
    private let night: Bool
    private let inView: Bool
    private let page: Page
    private let foot: (CGFloat) -> Foot
    /// How far past its end the page has been pulled, 0 to 1; 1 turns it when let go.
    @State private var pull: CGFloat = 0

    init(page number: Int, focus: ReadingFocus, sheet: PageSheet, night: Bool, inView: Bool,
         @ViewBuilder page: () -> Page, @ViewBuilder foot: @escaping (CGFloat) -> Foot) {
        self.number = number
        self.focus = focus
        self.sheet = sheet
        self.night = night
        self.inView = inView
        self.page = page()
        self.foot = foot
    }

    var body: some View {
        let screen = focus.screen, hand = sheet.hand(of: number)
        ScrollView(.vertical) {
            VStack(spacing: 18) {
                page
                foot(pull)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(PageSheet.content)).minY } action: { sheet.foot(of: number, at: $0) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 54)       // clear of the soft edge over the tab bar
            .coordinateSpace(.named(PageSheet.content))
            .background(alignment: .top) { ScrollFinder(hand: hand) }
        }
        .scrollIndicators(.hidden)
        .readsUnder(focus, hand: hand, night: night, inView: inView)
        .scrollBounceBehavior(.always, axes: .vertical)
        .onScrollGeometryChange(for: CGFloat.self) { g in
            let beyond = g.contentOffset.y - ReadingFocus.end(g, screen: screen)
            return (min(1, max(0, beyond / PageSheet.mark)) * 40).rounded() / 40
        } action: { _, now in
            // It grows only under a pull: a scroll that ran into the end said that letting go turns the page, and it doesn't.
            if now < pull || now > pull && sheet.fromFoot { pull = now }
        }
    }
}

/// A sura's name where it opens in the page: cream on teal, the card's own colours at the top.
struct SuraHeader: View {
    let name: String

    var body: some View {
        Text(Copy.Reader.sura(name)).font(Typo.display(20)).foregroundStyle(Palette.onNight)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(Palette.teal, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.vertical, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ReaderSettingsSheet: View {
    @Environment(AppModel.self) private var model
    let suras: [Int]
    @State private var history = false
    /// The theme pressed, until the page has turned to it.
    @State private var chosen: AppSettings.ReaderTheme?

    var body: some View {
        @Bindable var model = model
        FittedSheet(about: 530) {
            VStack(alignment: .leading, spacing: 22) {
                ScreenHeader(title: Copy.Reader.settings)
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
            .padding(24)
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
