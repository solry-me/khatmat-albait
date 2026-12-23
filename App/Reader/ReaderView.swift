import SwiftUI
import WirdCore

/// The Mushaf tab: verse cards by default (swipe to mark read), or whole mushaf pages, chosen in
/// the reader settings.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    /// «العودة إلى العائلة»: the house this part belongs to.
    var openFamily: () -> Void = {}
    @State private var showSettings = false
    /// The suras open in the reader when its settings were opened: their read verses are the ones listed.
    @State private var suras: [Int] = []

    private var night: Bool { model.settings.readerIsNight(system: colorScheme) }

    var body: some View {
        Group {
            switch model.settings.readerLayout {
            case .verses: VerseReader(night: night, openFamily: openFamily, openSettings: openSettings)
            case .pages: PageReader(night: night, openFamily: openFamily, openSettings: openSettings)
            }
        }
        // The tab bar stays where it is, as on every tab: it stepped aside after a verse and came back
        // on a tap, and nobody could say when (owner, 23 Dec 2026: "the tab hiding is very
        // inconsistent"). What scrolls down to it melts away above it.
        .tabBarScrim(dark: night)
        // A sync may move the open part to someone else or finish the household's khatmah. The
        // page stays where it is (it used to jump to the personal bookmark, an unrelated passage:
        // r36 #4); the reader says what changed and offers the way back (FamilyPartNotice).
        .id(model.readerPart)
        .modifier(StaysAwake(activity: [model.readerPage, model.readerMarks.count, model.readerJump]))
        .plainPage(dark: night)
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet(suras: suras).paperSheet() }
        .task { if ["reader-settings", "reader-verses"].contains(ScreenshotMode.screen) { showSettings = true } }
    }

    private func openSettings(_ suras: [Int]) {
        self.suras = suras
        showSettings = true
    }
}

/// The mushaf, page by page, right to left. A page counts as read when the reader comes to its foot and
/// pulls up (or taps there), which also turns to the next; or turns sideways after spending at least
/// `autoReadSeconds` on it.
struct PageReader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model
    let night: Bool
    var openFamily: () -> Void = {}
    var openSettings: ([Int]) -> Void
    @State private var visiblePage: Int?
    @State private var arrivedAt = Date()
    @State private var showIndex = false
    /// The page on its way out (up) and the next on its way in, when turned from the foot.
    @State private var lift: CGFloat = 0
    @State private var shown = 1.0
    @State private var turning: Task<Void, Never>?
    /// Pages marked here since the mushaf opened, latest last.
    @State private var marks: [AppModel.ReadingMark] = []
    /// Pages turned by a press, for VoiceOver (`ReaderHeader.turned`).
    @State private var turned = 0
    @Environment(\.scenePhase) private var scenePhase

    static let autoReadSeconds: TimeInterval = 20

    var body: some View {
        let page = visiblePage ?? model.readerPage
        VStack(spacing: 0) {
            ReaderHeader(at: model.readerVerses(onPage: page).first ?? model.quran.firstVerse(onPage: page), night: night,
                         openFamily: openFamily, openIndex: { showIndex = true },
                         openSettings: { openSettings(Set(model.readerVerses(onPage: model.readerPage).map(\.sura)).sorted()) },
                         undo: model.canUndo(marks) ? undoLast : nil, turned: turned)
                .scrollIfTooTall()
                .layoutPriority(1)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(model.readerPages, id: \.self) { p in
                        MushafPage(page: p, night: night, fontSize: model.settings.readerFontSize,
                                   isRead: model.isReaderPageRead(p), canMark: model.readerPartChange == nil,
                                   next: p < model.readerPages.upperBound ? p + 1 : nil) { finish(p) }
                        .containerRelativeFrame(.horizontal)
                        .id(p)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $visiblePage)
            .scrollIndicators(.hidden)
            .offset(y: lift)
            .opacity(shown)
            .frame(minHeight: 144)
        }
        .sheet(isPresented: $showIndex) {
            let page = visiblePage ?? model.readerPage
            ReaderIndexSheet(sura: (model.readerVerses(onPage: page).first ?? model.quran.firstVerse(onPage: page)).sura, page: page) { place in
                switch place {
                // Setting readerPage before the scroll moves keeps the page left from counting as
                // read (it wasn't turned; `onChange(of: visiblePage)` credits only a turn).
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
        .onAppear {
            visiblePage = model.readerPage
            arrivedAt = .now
        }
        .onDisappear { turning?.cancel() }
        .onChange(of: model.readerPage) { _, newValue in
            visiblePage = newValue
        }
        .onChange(of: scenePhase) { _, _ in arrivedAt = .now }
        .onChange(of: visiblePage) { old, new in
            defer { arrivedAt = .now }
            // A bookmark or family jump has already updated readerPage. Only a turn in
            // this scroll view can credit the previous page or hide the tab bar.
            guard let new, new != model.readerPage else { return }
            if let old, old == model.readerPage, scenePhase == .active {
                if Date().timeIntervalSince(arrivedAt) >= Self.autoReadSeconds {
                    markRead(old)
                }
            }
            model.readerPage = new
        }
    }

    /// The foot of a page: it is read, and the next one rises into its place from below, the way the
    /// finger was going.
    private func finish(_ page: Int) {
        // One turn at a time, and only from the page in view.
        guard turning == nil, page == model.readerPage else { return }
        if model.readerPartChange == nil, !model.isReaderPageRead(page) { markRead(page) }
        // The last page has no next: its button goes once it's read.
        guard page < model.readerPages.upperBound else { turned += 1; return }
        guard !reduceMotion else { model.readerPage = page + 1; turned += 1; return }
        withAnimation(.easeIn(duration: 0.17)) { lift = -80; shown = 0 }
        turning = Task {
            defer { turning = nil }
            try? await Task.sleep(for: .milliseconds(180))
            // Somewhere else was opened meanwhile (the index, a reminder): that wins.
            if !Task.isCancelled, model.readerPage == page {
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) {
                    model.readerPage = page + 1
                    visiblePage = page + 1
                    lift = 90
                }
                try? await Task.sleep(for: .milliseconds(40))
                turned += 1
            }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) { lift = 0; shown = 1 }
        }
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

extension AppSettings {
    /// Whether the mushaf shows its night page, given the system appearance.
    func readerIsNight(system: ColorScheme) -> Bool {
        switch readerTheme {
        case .auto: return system == .dark
        case .paper: return false
        case .night: return true
        }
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
    /// The page after this one, if any.
    let next: Int?
    let finish: () -> Void

    var body: some View {
        let model = QuranPageModel(page: page)
        // Scale only the UIKit run. Typo.quran already scales the basmala relative to body.
        let style = QuranTextStyle(fontSize: CGFloat(fontSize) * bodyScale,
                                   ink: night ? Palette.pageNightInk : Palette.pageInk,
                                   marker: night ? Palette.markerNight : Palette.markerPaper)
        PullToTurn(enabled: next != nil, turn: finish) {
            VStack(spacing: 6) {
                ForEach(model.blocks) { block in
                    switch block {
                    case let .suraHeader(sura, _):
                        SuraHeader(name: sura.name)
                    case let .basmala(text, _):
                        Text(text)
                            .font(Typo.quran(fontSize * 0.92))
                            .foregroundStyle(Color(style.ink))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 2)
                    case let .verses(refs):
                        QuranVersesText(refs: refs, style: style)
                            .accessibilityRepresentation {
                                VStack {
                                    ForEach(refs, id: \.self) { ref in
                                        Text(verbatim: Copy.Reader.spokenVerse(ref.aya, Quran.shared.displayParts(ref).body))
                                    }
                                }
                            }
                    }
                }
                Text(page.ar).font(Typo.display(15)).foregroundStyle(Color(style.ink).opacity(0.7))
                    .padding(.top, 6)
                    .accessibilityLabel(Copy.Reader.page(page))
                    .accessibilityValue(isRead ? Copy.Reader.pageRead : "")
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 12)
            .frosted(radius: 26, tint: night ? Palette.plainCardNight : Color(hex: 0xFFFCF5))
        } foot: { pull in
            PageFoot(page: page, next: next, isRead: isRead, canMark: canMark, pull: pull,
                     ink: Color(style.ink), finish: finish)
        }
    }
}

/// What to do at the foot of a page: pull up, or press. Its ring fills as the page is pulled, and says
/// plainly what letting go does.
private struct PageFoot: View {
    let page: Int
    let next: Int?
    let isRead: Bool
    let canMark: Bool
    let pull: CGFloat
    let ink: Color
    let finish: () -> Void

    /// Pulling past the foot is read from iOS 18's scroll views; before them the foot is pressed.
    private func hint(_ next: Int) -> String {
        let only = isRead || !canMark
        if #available(iOS 18.0, *) { return only ? Copy.Reader.pullUp : Copy.Reader.pullUpTo(next) }
        return only ? Copy.Reader.press : Copy.Reader.pressTo(next)
    }

    var body: some View {
        let ready = pull >= 1
        if next != nil || (canMark && !isRead) {
            Button(action: finish) {
                VStack(spacing: 10) {
                    ZStack {
                        Circle().fill(ready ? Palette.palm : Palette.control)
                        Circle().trim(from: 0, to: pull).stroke(Palette.palmDeep, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .padding(-5)
                        Image(systemName: next == nil ? "checkmark" : "arrow.up")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(ready ? Palette.onAccent : ink)
                            .offset(y: -4 * pull)
                    }
                    .frame(width: 52, height: 52)
                    .scaleEffect(ready ? 1.12 : 1)
                    VStack(spacing: 2) {
                        Text(isRead || !canMark ? next.map(Copy.Reader.page) ?? "" : Copy.Reader.markPage(page))
                            .font(Typo.display(19)).foregroundStyle(ink)
                        if let next {
                            Text(hint(next))
                                .font(Typo.caption).foregroundStyle(ink.opacity(0.75))
                        }
                    }
                    .multilineTextAlignment(.center)
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .animation(.spring(response: 0.25, dampingFraction: 0.6), value: ready)
            }
            .buttonStyle(FlatPressStyle())
            .sensoryFeedback(.impact(weight: .medium), trigger: ready) { _, now in now }
            .accessibilityLabel(spoken)
            .accessibilityHint(next.map(Copy.Reader.turnsTo) ?? "")
        }
    }

    /// The press alone: the words under it speak of pulling, and the arrow was read out as well.
    private var spoken: String {
        if canMark && !isRead { return Copy.Reader.markPage(page) }
        return next.map(Copy.Reader.page) ?? ""
    }
}

/// A page and its foot in one scroll. Pulled past its end and let go beyond the mark, it turns. How far it
/// has been pulled lives here, so the page above, held as it was made, isn't laid out again for every step of
/// the ring. Before iOS 18 there is no scroll geometry to follow: the foot is pressed instead.
private struct PullToTurn<Page: View, Foot: View>: View {
    private let enabled: Bool
    private let turn: () -> Void
    private let page: Page
    private let foot: (CGFloat) -> Foot
    /// How far past its end the page is, 0 to 1, whoever moved it there.
    @State private var past: CGFloat = 0
    /// The same, when it is a pull; 1 turns the page when let go.
    private var pull: CGFloat { enabled && fromFoot ? past : 0 }
    /// The finger went down with the foot already in view. A long scroll that runs into the end is reading,
    /// not turning: it shot through three pages and counted them all read (the robot finger, 23 Dec 2026).
    @State private var fromFoot = false

    init(enabled: Bool, turn: @escaping () -> Void, @ViewBuilder page: () -> Page, @ViewBuilder foot: @escaping (CGFloat) -> Foot) {
        self.enabled = enabled
        self.turn = turn
        self.page = page()
        self.foot = foot
    }

    var body: some View {
        let scroll = ScrollView(.vertical) {
            VStack(spacing: 18) {
                page
                foot(pull)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 54)       // clear of the fade over the tab bar
        }
        .scrollIndicators(.hidden)
        .meltsUnderHeader()
        if #available(iOS 18.0, *) {
            scroll
                .scrollBounceBehavior(.always, axes: .vertical)
                // 48 pt past the end counts: about 95 of the finger's, after the scroll view's own resistance.
                .onScrollGeometryChange(for: CGFloat.self) { g in
                    let part: CGFloat = min(1, max(0, Self.beyondEnd(g) / 48))
                    return (part * 40).rounded() / 40
                } action: { _, now in
                    if now != past { past = now }
                }
                .onScrollPhaseChange { old, new, context in
                    let held = new == .tracking || new == .interacting
                    if held, old != .tracking, old != .interacting {
                        fromFoot = Self.beyondEnd(context.geometry) >= -16
                    }
                    // Let go (not still under the finger) past the mark.
                    if old == .interacting, !held {
                        if pull >= 1 { turn() }
                        fromFoot = false
                    }
                }
        } else {
            scroll
        }
    }

    /// How far the page has been pulled past where it comes to rest; below zero, how much is left to scroll. What
    /// is visible runs on under the tab bar, so at rest it already ends the bar's height (83 pt) below the
    /// content. Left out, that alone was more than a full pull: any touch at a page's foot turned the page and
    /// counted it (measured on the simulator, 24 Dec 2026).
    @available(iOS 18.0, *)
    private nonisolated static func beyondEnd(_ g: ScrollGeometry) -> CGFloat {
        g.visibleRect.maxY - max(g.contentSize.height + g.contentInsets.bottom, g.visibleRect.height - g.contentInsets.top)
    }
}

/// A sura's name where it opens in the page: cream on teal, the card's own colours at the top.
struct SuraHeader: View {
    let name: String

    var body: some View {
        Text(Copy.Reader.sura(name)).font(Typo.display(20)).foregroundStyle(Color(hex: 0xFFF6E3))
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
    @State private var height: CGFloat = 520

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 22) {
            ScreenHeader(title: Copy.Reader.settings)
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.fontSize).font(Typo.bodyBold)
                // «ع» small and large, like the reader's own size button (a bare alef read as «١»).
                HStack(spacing: 14) {
                    Text("ع").font(Typo.quran(16)).accessibilityHidden(true)
                    Slider(value: $model.settings.readerFontSize, in: 19...36, step: 1)
                        .accessibilityLabel(Copy.Reader.fontSize)
                    Text("ع").font(Typo.quran(30)).accessibilityHidden(true)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.layout).font(Typo.bodyBold)
                Segments(options: [(AppSettings.ReaderLayout.verses, Copy.Reader.layoutVerses),
                                   (.pages, Copy.Reader.layoutPages)],
                         selection: Binding(get: { model.settings.readerLayout },
                                            set: { model.settings.readerLayoutChoice = $0 }))
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.theme).font(Typo.bodyBold)
                Segments(options: [(AppSettings.ReaderTheme.auto, Copy.Reader.themeAuto),
                                   (.paper, Copy.Reader.themePaper), (.night, Copy.Reader.themeNight)],
                         selection: $model.settings.readerTheme)
            }
            // Verse by verse, what's read leaves the list: this is where all of it can be put back
            // («تراجُع» on the sura's card takes back the latest).
            if model.settings.readerLayout == .verses {
                GroupCard {
                    Button { history = true } label: {
                        ListRow(symbol: "arrow.uturn.backward", title: Copy.Reader.readTitle) { Chevron() }
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(Copy.Reader.source).font(Typo.small).foregroundStyle(Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .scrollIfTooTall()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.height(height)])
        .sheet(isPresented: $history) {
            // The page's first sura stood for the one being read, and seventeen suras never begin a page.
            ReadVersesSheet(suras: suras.isEmpty ? [(model.readerVerses(onPage: model.readerPage).first ?? VerseRef(1, 1)).sura] : suras)
                .presentationDetents([.medium, .large])
                .paperSheet()
        }
        .task { if ScreenshotMode.screen == "reader-verses" { history = true } }
    }
}
