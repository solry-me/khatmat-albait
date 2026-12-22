import SwiftUI
import WirdCore

/// The Mushaf tab: verse cards by default (swipe to mark read), or whole mushaf pages, chosen in
/// the reader settings.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    let tabsHidden: Bool
    /// «العودة إلى العائلة»: the house this part belongs to.
    var openFamily: () -> Void = {}
    @State private var showSettings = false

    private var night: Bool { model.settings.readerIsNight(system: colorScheme) }

    var body: some View {
        Group {
            switch model.settings.readerLayout {
            case .verses: VerseReader(night: night, openFamily: openFamily) { showSettings = true }
            case .pages: PageReader(night: night, openFamily: openFamily) { showSettings = true }
            }
        }
        // Room at the foot for that button, so it never covers «قرأتُ هذه الصفحة» (r42 #2).
        .contentMargins(.bottom, tabsHidden ? 56 : 0, for: .scrollContent)
        // Verses melt away above the bar instead of showing through it (whole pages have their own foot).
        .tabBarScrim(dark: night, hidden: tabsHidden || model.settings.readerLayout == .pages)
        // While the bar steps aside for reading, a small glass button sits where it was and brings
        // it back (a tap anywhere does too). In the sura card it made the card change size and the
        // verses jump each time the bar hid (r40 #2).
        .overlay(alignment: .bottom) {
            if tabsHidden {
                GlassIconButton(symbol: "chevron.up", label: Copy.Reader.showTabs, size: 44) { model.readerFocus = false }
                    .padding(.bottom, 6)
            }
        }
        // A sync may move the open part to someone else or finish the household's khatmah. The
        // page stays where it is (it used to jump to the personal bookmark, an unrelated passage:
        // r36 #4); the reader says what changed and offers the way back (FamilyPartNotice).
        .id(model.readerPart)
        .modifier(StaysAwake(activity: [model.readerPage, model.readerMarks.count, model.readerJump]))
        .plainPage(dark: night)
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet().presentationDetents([.height(470)]).paperSheet() }
        .task { if ScreenshotMode.screen == "reader-settings" { showSettings = true } }
    }
}

/// The mushaf, page by page, right to left. A page counts as read when the user taps
/// «قرأتُ هذه الصفحة», or moves on after spending at least `autoReadSeconds` on it.
struct PageReader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model
    let night: Bool
    var openFamily: () -> Void = {}
    var openSettings: () -> Void
    @State private var visiblePage: Int?
    @State private var arrivedAt = Date()
    @State private var showIndex = false
    @Environment(\.scenePhase) private var scenePhase

    static let autoReadSeconds: TimeInterval = 20

    var body: some View {
        let page = visiblePage ?? model.readerPage
        VStack(spacing: 0) {
            topBar(page: page)
                .scrollIfTooTall()
                .layoutPriority(1)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(model.readerPages, id: \.self) { p in
                        MushafPage(page: p, night: night, fontSize: model.settings.readerFontSize,
                                   isRead: model.isReaderPageRead(p), canMark: model.readerPartChange == nil) {
                            model.markRead(page: p)
                        }
                        .containerRelativeFrame(.horizontal)
                        .id(p)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $visiblePage)
            .scrollIndicators(.hidden)
            .simultaneousGesture(TapGesture().onEnded { if model.readerFocus { model.readerFocus = false } })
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
            }
            .presentationDetents([.large])
            .paperSheet()
        }
        .task { if ScreenshotMode.screen == "reader-pages-index" { showIndex = true } }
        .onAppear {
            visiblePage = model.readerPage
            arrivedAt = .now
        }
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
                    model.markRead(page: old)
                }
                model.readerFocus = true
            }
            model.readerPage = new
        }
    }

    private func topBar(page: Int) -> some View {
        let quran = model.quran
        let first = model.readerVerses(onPage: page).first ?? quran.firstVerse(onPage: page)
        let sura = quran.sura(first.sura)
        let part = model.readerPart.map { Copy.Reader.familyPart($0.juz) } ?? Copy.Reader.juz(quran.juz(of: first))
        let ink = night ? Color(Palette.pageNightInk) : Palette.ink
        let done = model.isWirdDone
        return VStack(spacing: 12) {
            let location = VStack(alignment: .leading, spacing: 1) {
                Text(Copy.Reader.sura(sura.name)).font(Typo.display(22)).foregroundStyle(ink)
                // Ink at 78% (GLASS.md's subtitle on the wash): 60% measured 4.3–4.5:1.
                Text(verbatim: "\(part)، \(Copy.Reader.page(page))")
                    .font(Typo.caption).foregroundStyle(ink.opacity(0.78))
            }
            // The index too: this layout had no way to a sura, a juz or a page but turning to it.
            let controls = GlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    RoundStepButton(symbol: "list.bullet", label: Copy.Reader.suraIndex) { showIndex = true }
                    RoundStepButton(symbol: "gearshape", label: Copy.Reader.settings, action: openSettings)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    location.fixedSize()
                    Spacer(minLength: 0)
                    controls
                }
                VStack(alignment: .leading, spacing: 4) {
                    controls.frame(maxWidth: .infinity, alignment: .trailing)
                    location.fixedSize(horizontal: false, vertical: true)
                }
            }
            // Today's reading, at a glance while turning pages; or, once the family part open
            // here is no longer this reader's, what changed and the way back.
            if let change = model.readerPartChange {
                FamilyPartNotice(change: change, ink: ink, openFamily: openFamily)
            } else {
            HStack(spacing: 10) {
                if model.shownTargetToday == 0 {
                    Text(model.pagesReadToday > 0 ? Copy.Home.pagesToday(model.pagesReadToday)
                         : (model.isPausedToday ? Copy.Home.restToday : Copy.Home.noWirdToday))
                        .font(Typo.smallBold).foregroundStyle(ink.opacity(0.8))
                } else {
                    // Reading a family part: this count is still the personal day's (r31).
                    Text(model.readerPart != nil ? Copy.Reader.personalLabel : Copy.Home.wirdLabel)
                        .font(Typo.smallBold).foregroundStyle(ink.opacity(0.7))
                    // Deep amber, deep palm once done: saffron and palm were 1.8:1 and 2.9:1 on the
                    // paper page (r39 #9); at night they resolve to their bright shades.
                    ReadingProgressBar(fraction: model.todayRecord.progress, fill: done ? Palette.palmDeep : Palette.amber, height: 14)
                        .environment(\.colorScheme, night ? .dark : .light)
                        .scaleEffect(y: 0.8)
                        .accessibilityHidden(true)
                    Group {
                        if done {
                            // Deep palm: day palm is too faint for an 11 pt mark on the pale page.
                            Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Palette.palmDeep)
                                .accessibilityHidden(true)
                        }
                        Text(Copy.Reader.todayCounter(model.pagesReadToday, model.targetToday))
                            .font(Typo.smallBold).foregroundStyle(ink.opacity(0.8))
                    }
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.4), value: model.pagesReadToday)
            // One line to VoiceOver: «قراءة اليوم، ١٢ من ٢١».
            .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 6)
        .padding(.bottom, 10)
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

struct MushafPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var bodyScale: CGFloat = 1
    let page: Int
    let night: Bool
    let fontSize: Double
    let isRead: Bool
    /// False once the family part open here is no longer this reader's: nothing to mark.
    var canMark = true
    let markRead: () -> Void

    var body: some View {
        let model = QuranPageModel(page: page)
        // Scale only the UIKit run. Typo.quran already scales the basmala relative to body.
        let style = QuranTextStyle(fontSize: CGFloat(fontSize) * bodyScale,
                                   ink: night ? Palette.pageNightInk : Palette.pageInk,
                                   marker: night ? Palette.markerNight : Palette.markerPaper)
        let gold = Color(night ? Palette.markerNight : Palette.markerPaper)
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ScrollView(.vertical) {
            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    ForEach(model.blocks) { block in
                        switch block {
                        case let .suraHeader(sura, _):
                            SuraHeader(name: sura.name, color: gold)
                        case let .basmala(text, _):
                            Text(text)
                                .font(Typo.quran(fontSize * 0.92))
                                .foregroundStyle(Color(style.ink))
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
                    PageMedallion(page: page, color: gold, ink: Color(style.ink))
                        .padding(.top, 10)
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 14)
                .background(Color(night ? Palette.pageNight : Palette.pagePaper), in: shape)
                .overlay { SpineShade(page: page, night: night) }
                // A fine double rule inside the edge, as in a printed mushaf.
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(gold.opacity(0.55), lineWidth: 1)
                        .padding(7)
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(gold.opacity(0.28), lineWidth: 0.7)
                            .padding(10))
                        .allowsHitTesting(false)
                }
                // A page lifted off the desk by a soft shadow, as a sheet of paper is.
                .shadow(color: .black.opacity(night ? 0.45 : 0.12), radius: 12, y: 4)

                if isRead {
                    // Read, said plainly where the button was: iOS's bare palm check and the word.
                    // Not a circle tick (gone app-wide) and not a pill, which read as a second,
                    // greyed-out button. As tall as the button, so the page doesn't jump.
                    HStack(spacing: 6) {
                        ListCheck(kind: .done)
                        Text(Copy.Reader.marked).font(Typo.bodyBold).foregroundStyle(Color(style.ink))
                    }
                    .frame(minHeight: 50)       // a floor, so large text isn't squeezed
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                } else if canMark {
                    Button(action: markRead) {
                        Text(Copy.Reader.markRead)
                    }
                    .buttonStyle(PrimaryButtonStyle(height: 50, radius: 18))
                    .frame(maxWidth: 260)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.75), value: isRead)
            .sensoryFeedback(.success, trigger: isRead) { _, new in new }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }
}

/// The page number in an eight-pointed star, at the foot of the page.
struct PageMedallion: View {
    let page: Int
    let color: Color
    let ink: Color

    var body: some View {
        ZStack {
            StarShape().fill(color.opacity(0.12))
            StarShape().stroke(color, lineWidth: 1.2)
            Text(page.ar).font(Typo.naskh(page > 99 ? 12 : 14)).foregroundStyle(ink.opacity(0.75))
        }
        .frame(width: 40, height: 40)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Reader.page(page))
    }
}

/// In the printed mushaf odd pages sit on the right and even pages on the left. A soft shadow on
/// the inner (spine) edge tells the reader which side of the open book they're on.
struct SpineShade: View {
    let page: Int
    let night: Bool

    var body: some View {
        // Odd page = right-hand page, so its spine is on the left edge (and vice versa).
        let spineOnLeft = page % 2 == 1
        LinearGradient(colors: [Color.black.opacity(night ? 0.35 : 0.07), .clear],
                       startPoint: spineOnLeft ? .leading : .trailing,
                       endPoint: spineOnLeft ? .trailing : .leading)
            .frame(width: 26)
            .frame(maxWidth: .infinity, alignment: spineOnLeft ? .leading : .trailing)
            .environment(\.layoutDirection, .leftToRight)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .allowsHitTesting(false)
    }
}

struct SuraHeader: View {
    let name: String
    let color: Color

    var body: some View {
        ZStack {
            Capsule().stroke(color, lineWidth: 1.2)
            Capsule().inset(by: 3.5).stroke(color.opacity(0.35), lineWidth: 0.8)
            HStack {
                StarShape().fill(color).frame(width: 9, height: 9)
                Spacer()
                Text(Copy.Reader.sura(name)).font(Typo.naskh(20)).foregroundStyle(color)
                Spacer()
                StarShape().fill(color).frame(width: 9, height: 9)
            }
            .padding(.horizontal, 16)
        }
        .frame(minHeight: 46)       // the frame grows round the name at large text sizes
        .padding(.vertical, 6)
    }
}

struct ReaderSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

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
            Text(Copy.Reader.source).font(Typo.small).foregroundStyle(Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(24)
        .scrollIfTooTall()
        .environment(\.layoutDirection, .rightToLeft)
    }
}
