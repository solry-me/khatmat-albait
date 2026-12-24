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
/// which brings up the next; pulled down at its top, the page before comes back. (They also turned sideways, and
/// counted if twenty seconds had gone by; owner, 24 Dec 2026: "remove the left-right slide gesture".)
struct PageReader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model
    let night: Bool
    let focus: ReadingFocus
    var openFamily: () -> Void = {}
    var openSettings: ([Int]) -> Void
    @State private var showIndex = false
    /// The page on its way out, over which the new one comes; and the next one, laid out unseen while this is read, so
    /// that nothing waits for it when it is pulled up.
    @State private var leaving: Int?
    @State private var waiting: Int?
    /// How far the new page still is from its place (below it, or above it when going back), out of the whole `way`.
    @State private var left: CGFloat = 0
    @State private var way: CGFloat = 0
    /// How much the new page's words show (its paper is there from the start, over the edge that was pulled up), and
    /// how much of the old page.
    @State private var coming = 1.0
    @State private var going = 1.0
    @State private var turning: Task<Void, Never>?
    /// The page being turned to. Any other that opens meanwhile wins.
    @State private var heading: Int?
    @State private var feet = PageFeet()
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
                ForEach(Set([leaving, page, waiting].compactMap { $0 }).sorted(), id: \.self) { p in
                    MushafPage(page: p, night: night, fontSize: model.look.fontSize,
                               isRead: isRead(p), canMark: model.readerPartChange == nil,
                               next: p < model.readerPages.upperBound ? p + 1 : nil,
                               before: p > model.readerPages.lowerBound ? p - 1 : nil,
                               focus: focus, inView: p == page, words: p == page ? coming : 1,
                               shift: p == page ? left : p == leaving ? left - way : 0,
                               feet: feet, finish: { finish(p) }, back: { goBack(from: p) })
                        .opacity(p == page ? 1 : p == leaving ? going : 0)
                        // The later page over the foot of the one before it, whichever way they go.
                        .zIndex(Double(p))
                        .allowsHitTesting(p == page)
                        .accessibilityHidden(p != page)
                }
            }
            .coordinateSpace(.named(PageFeet.space))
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
            // Once this one stands and is being read.
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled { waiting = page < model.readerPages.upperBound ? page + 1 : nil }
        }
        .onDisappear { settle() }
        .onChange(of: page) { _, now in
            // Opened some other way (the index, a reminder, «تراجُع»), it stands there at once, with the card.
            if now != heading { settle(); focus.show() }
        }
    }

    /// The foot of a page: it is read, and the next one comes up.
    private func finish(_ page: Int) {
        // One turn at a time, and only from the page in view.
        guard turning == nil, page == model.readerPage else { return }
        let done = model.isWirdDone
        if model.readerPartChange == nil, !isRead(page) { markRead(page) }
        // The day's last page: the card comes to say so (`ReadingFocus.dayDone`), and the next page makes room for it.
        if model.isWirdDone, !done { focus.show() }
        // Marking it may itself have opened another: Ramadan's khatmah begins at al-Fatiha.
        guard page == model.readerPage else { return }
        // The last page has no next: its button goes once it's read.
        guard page < model.readerPages.upperBound else { turned += 1; return }
        turn(from: page, to: page + 1)
    }

    private func goBack(from page: Int) {
        guard turning == nil, page == model.readerPage, page > model.readerPages.lowerBound else { return }
        turn(from: page, to: page - 1)
    }

    /// The new page goes the rest of the way in one movement, and the old one goes with it, as if they were one long
    /// sheet: the next one from where its edge already shows under the finger, the one before from right over this one.
    /// The card and the tab bar stay as they were: with them away, the new page comes to rest under the clock.
    /// (The old one faded out, and the new one faded in from somewhere else: owner, 24 Dec 2026, "jarring".)
    private func turn(from old: Int, to new: Int) {
        let hand = feet.hand(of: new)
        // A page too short to begin under the clock begins under the card. (One not laid out yet is asked below.)
        if focus.on, hand.view != nil, !focus.canStand(hand) { focus.show() }
        guard !reduceMotion else {
            focus.turning = true
            focus.stand(hand)
            heading = new
            withAnimation(.easeInOut(duration: 0.2)) { model.readerPage = new }
            turned += 1
            turning = Task {
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                focus.rest(animated: false)
                heading = nil
                turning = nil
                focus.turning = false
            }
            return
        }
        /// Where a page's own top comes to rest.
        let place = (focus.on ? 0 : focus.card) + ReadingFocus.over, next = new > old
        func start(_ from: CGFloat) {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                leaving = old
                way = from
                left = from
                coming = 0
                going = 1
                model.readerPage = new
            }
        }
        /// False once something else has been opened: this turn is over, and nothing here is its to move.
        func after(_ ms: Int) async -> Bool {
            try? await Task.sleep(for: .milliseconds(ms))
            return !Task.isCancelled
        }
        heading = new
        focus.turning = true
        focus.stand(hand)
        turning = Task {
            guard !Task.isCancelled else { return }
            start(next ? max(0, (feet.tops[old] ?? 600) - place) : -2000)
            // A frame to be laid out where it starts from; more if it wasn't waiting.
            guard await after(next && waiting == new ? 20 : 60) else { return }
            if focus.on {
                // On a busy phone it takes a little longer to be laid out.
                for _ in 0..<12 where hand.view.map({ $0.contentSize.height < 1 }) ?? true {
                    guard await after(20) else { return }
                }
                if focus.canStand(hand) {
                    focus.stand(hand)
                } else {
                    // It has turned out short: the card comes, and the page goes that much less far.
                    focus.show()
                    left -= focus.card
                    way -= focus.card
                }
            }
            if !next, let top = feet.tops[new] {
                // As tall as it has turned out to be.
                start(-max(200, top + 2000 - place))
                guard await after(20) else { return }
            }
            withAnimation(.easeOut(duration: next ? 0.2 : 0.08)) { coming = 1 }
            withAnimation(.spring(response: next ? 0.5 : 0.58, dampingFraction: 0.9)) { left = 0 }
            withAnimation(.easeIn(duration: 0.34)) { going = 0 }
            turned += 1
            guard await after(next ? 480 : 560) else { return }
            leaving = nil
            heading = nil
            turning = nil
            focus.turning = false
        }
    }

    /// Every page in its place, with nothing on its way.
    private func settle() {
        turning?.cancel()
        turning = nil
        heading = nil
        focus.turning = false
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { leaving = nil; left = 0; way = 0; coming = 1; going = 1 }
    }

    /// Counted, and every verse of it still marked: one taken back from the list of those read is read with its page.
    private func isRead(_ page: Int) -> Bool {
        model.isReaderPageRead(page) && model.readerVerses(onPage: page).allSatisfy(model.readerMarks.contains)
    }

    private func markRead(_ page: Int) {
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
        model.readerPage = last.page
        turned += 1
    }
}

/// Where the top edge of the next page shows at the foot of each one laid out, and each one's scroll. Not observed: it
/// changes at every step of a scroll.
@MainActor
final class PageFeet {
    nonisolated static let space = "mushaf pages"
    var tops: [Int: CGFloat] = [:]
    private var hands: [Int: ScrollHand] = [:]

    func hand(of page: Int) -> ScrollHand {
        if let hand = hands[page] { return hand }
        hands = hands.filter { abs($0.key - page) < 3 }
        let hand = ScrollHand()
        hands[page] = hand
        return hand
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
    /// How much its words show, and how far from its place the page stands, while turning.
    let words: Double
    let shift: CGFloat
    let feet: PageFeet
    let finish: () -> Void
    let back: () -> Void

    var body: some View {
        let model = QuranPageModel(page: page)
        let ink = Color(night ? Palette.pageNightInk : Palette.pageInk), paper = night ? Palette.plainCardNight : Color(hex: 0xFFFCF5)
        PullToTurn(on: next != nil, back: before != nil, focus: focus, hand: feet.hand(of: page), night: night, inView: inView, shift: shift,
                   turn: finish, goBack: back, footAt: { feet.tops[page] = $0 }) {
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
            .opacity(words)
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
            .frosted(radius: 26, tint: paper)
            .contentShape(Rectangle())
            .onTapGesture(perform: focus.toggle)
        } head: { pull in
            if let before { PageHead(before: before, pull: pull, ink: ink) }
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

/// Over a page pulled down at its top: the one before it, and when letting go brings it back.
private struct PageHead: View {
    let before: Int
    let pull: CGFloat
    let ink: Color

    var body: some View {
        let ready = pull >= 1
        VStack(spacing: 8) {
            Text(ready ? Copy.Reader.letGo : Copy.Reader.page(before)).font(Typo.display(17)).foregroundStyle(ink)
                .contentTransition(.opacity)
            Capsule().fill(ready ? Palette.palmDeep : ink.opacity(0.32)).frame(width: 30 + 40 * pull, height: 5)
        }
        .opacity(min(1, pull * 1.6))
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: ready)
        .sensoryFeedback(.impact(weight: .medium), trigger: ready) { _, now in now }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// At the foot of a page, the next one, its top edge already in sight under this one with the handle iOS puts
/// on what can be pulled up. Pulling it (or pressing it) marks this page read and brings that one up. The
/// handle grows and turns green on the way, and once it is green letting go does it.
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
                .sensoryFeedback(.impact(weight: .medium), trigger: pull >= 1) { _, now in now }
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
                .contentTransition(.opacity)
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

/// A page and its foot in one scroll. Pulled past its end and let go beyond the mark, it turns; pulled down past its
/// top, it goes back. How far it has been pulled lives here, so the page itself, held as it was made, isn't laid out
/// again for every step of the way.
private struct PullToTurn<Page: View, Head: View, Foot: View>: View {
    private let on: Bool, back: Bool
    private let focus: ReadingFocus
    private let hand: ScrollHand
    private let night: Bool
    private let inView: Bool
    private let shift: CGFloat
    private let turn: () -> Void, goBack: () -> Void
    private let footAt: (CGFloat) -> Void
    private let page: Page
    private let head: (CGFloat) -> Head
    private let foot: (CGFloat) -> Foot
    /// How far past its end the page is, 0 to 1, whoever moved it there; and how far past its top.
    @State private var past: CGFloat = 0
    @State private var above: CGFloat = 0
    /// The same, when it is a pull; 1 turns the page when let go.
    private var pull: CGFloat { on && fromFoot ? past : 0 }
    private var pullDown: CGFloat { back && fromTop ? above : 0 }
    /// The finger went down with the foot already in view, or with the page at its top. A long scroll that runs into
    /// an end is reading, not turning: it shot through three pages and counted them all read (the robot finger, 23 Dec
    /// 2026).
    @State private var fromFoot = false
    @State private var fromTop = false

    init(on: Bool, back: Bool, focus: ReadingFocus, hand: ScrollHand, night: Bool, inView: Bool, shift: CGFloat, turn: @escaping () -> Void,
         goBack: @escaping () -> Void, footAt: @escaping (CGFloat) -> Void, @ViewBuilder page: () -> Page,
         @ViewBuilder head: @escaping (CGFloat) -> Head, @ViewBuilder foot: @escaping (CGFloat) -> Foot) {
        self.on = on
        self.back = back
        self.focus = focus
        self.hand = hand
        self.night = night
        self.inView = inView
        self.shift = shift
        self.turn = turn
        self.goBack = goBack
        self.footAt = footAt
        self.page = page()
        self.head = head
        self.foot = foot
    }

    var body: some View {
        let screen = focus.screen
        ScrollView(.vertical) {
            VStack(spacing: 18) {
                page.overlay(alignment: .top) { head(pullDown).fixedSize().offset(y: -50) }
                foot(pull)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(PageFeet.space)).minY } action: { footAt($0) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 54)       // clear of the soft edge over the tab bar
            // Turning, what is on the page moves and the scroll stays: moved itself, it would lose the room it keeps
            // for the card.
            .offset(y: shift)
            .background(alignment: .top) { ScrollFinder(hand: hand) }
            // Past the mark that turns it there is nothing more to see.
            .pullsNoFurther(than: 104, free: 60)
        }
        .scrollIndicators(.hidden)
        .readsUnder(focus, hand: hand, night: night, inView: inView)
        .scrollBounceBehavior(.always, axes: .vertical)
        .onScrollGeometryChange(for: Pulled.self) { g in
            Pulled(end: Self.part(Self.beyondEnd(g, screen: screen)), top: Self.part(-g.contentOffset.y - g.contentInsets.top))
        } action: { _, now in
            if now.end != past { past = now.end }
            if now.top != above { above = now.top }
        }
        .onScrollPhaseChange { old, new, context in
            let held = new == .tracking || new == .interacting
            if held, old != .tracking, old != .interacting {
                let g = context.geometry
                fromFoot = Self.beyondEnd(g, screen: focus.screen) >= -16
                fromTop = g.contentOffset.y + g.contentInsets.top <= 16
            }
            // Let go (not still under the finger) past the mark.
            if old == .interacting, !held {
                if pull >= 1 { turn() } else if pullDown >= 1 { goBack() }
                fromFoot = false
                fromTop = false
            }
        }
    }

    private struct Pulled: Equatable {
        var end, top: CGFloat
    }

    /// 48 pt past an end counts: about 95 of the finger's, after the scroll view's own resistance.
    private nonisolated static func part(_ beyond: CGFloat) -> CGFloat { (min(1, max(0, beyond / 48)) * 40).rounded() / 40 }

    /// How far the page has been pulled past where it comes to rest; below zero, how much is left to scroll.
    private nonisolated static func beyondEnd(_ g: ScrollGeometry, screen: CGFloat) -> CGFloat {
        g.contentOffset.y - ReadingFocus.end(g, screen: screen)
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
