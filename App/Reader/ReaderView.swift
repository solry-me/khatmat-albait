import SwiftUI
import WirdCore

/// The Mushaf tab: verse cards by default (swipe to mark read), or whole mushaf pages, chosen in
/// the reader settings.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var showSettings = false

    private var night: Bool { model.settings.readerIsNight(system: colorScheme) }

    var body: some View {
        Group {
            switch model.settings.readerLayout {
            case .verses: VerseReader(night: night) { showSettings = true }
            case .pages: PageReader(night: night) { showSettings = true }
            }
        }
        .background((night ? Color(Palette.pageNight) : Palette.paper).ignoresSafeArea())
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet().presentationDetents([.height(420)]).paperSheet(Palette.card) }
        .task { if ScreenshotMode.screen == "reader-settings" { showSettings = true } }
    }
}

/// The mushaf, page by page, right to left. A page counts as read when the user taps
/// «قرأتُ هذه الصفحة», or moves on after spending at least `autoReadSeconds` on it.
struct PageReader: View {
    @Environment(AppModel.self) private var model
    let night: Bool
    var openSettings: () -> Void
    @State private var visiblePage: Int?
    @State private var arrivedAt = Date()

    static let autoReadSeconds: TimeInterval = 20

    var body: some View {
        let page = visiblePage ?? model.readerPage
        VStack(spacing: 0) {
            topBar(page: page)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(1...Quran.pageCount, id: \.self) { p in
                        MushafPage(page: p, night: night, fontSize: model.settings.readerFontSize,
                                   isRead: model.todayRecord.pages.contains(p)) {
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
        }
        .onAppear {
            visiblePage = model.readerPage
            arrivedAt = .now
        }
        .onChange(of: model.readerPage) { _, newValue in
            visiblePage = newValue
        }
        .onChange(of: visiblePage) { old, new in
            if let old, Date().timeIntervalSince(arrivedAt) >= Self.autoReadSeconds {
                model.markRead(page: old)
            }
            arrivedAt = .now
            if let new { model.readerPage = new }
            if old != nil { model.readerFocus = true }
        }
    }

    private func topBar(page: Int) -> some View {
        let quran = model.quran
        let sura = quran.headerSura(ofPage: page)
        let ink = night ? Color(Palette.pageNightInk) : Palette.ink
        let done = model.isWirdDone
        return VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Copy.Reader.sura(sura.name)).font(Typo.display(22)).foregroundStyle(ink)
                    Text(verbatim: "\(Copy.Reader.juz(quran.juz(ofPage: page)))، \(Copy.Reader.page(page))")
                        .font(Typo.caption).foregroundStyle(ink.opacity(0.6))
                }
                Spacer()
                // (Not textformat.size: in Arabic it draws «عع», which reads like "٤٤".)
                RoundStepButton(symbol: "slider.horizontal.3", label: Copy.Reader.fontSize, action: openSettings)
            }
            // Today's reading, at a glance while turning pages.
            HStack(spacing: 10) {
                Text(Copy.Home.wirdLabel).font(Typo.smallBold).foregroundStyle(ink.opacity(0.7))
                ChunkyProgress(value: model.todayRecord.progress, fill: done ? Palette.palm : Palette.saffron)
                    .scaleEffect(y: 0.8)
                Group {
                    if done {
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Palette.palm)
                    }
                    Text(Copy.Reader.todayCounter(model.pagesReadToday, model.targetToday))
                        .font(Typo.smallBold).foregroundStyle(ink.opacity(0.8))
                }
            }
            .animation(.spring(response: 0.4), value: model.pagesReadToday)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 6)
        .padding(.bottom, 10)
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
    let page: Int
    let night: Bool
    let fontSize: Double
    let isRead: Bool
    let markRead: () -> Void

    var body: some View {
        let model = QuranPageModel(page: page)
        let style = QuranTextStyle(fontSize: fontSize,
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
                .overlay(shape.stroke(night ? Color.white.opacity(0.14) : Palette.edge, lineWidth: night ? 1.5 : 2))
                .background(shape.fill(night ? Color.black.opacity(0.55) : Palette.edge).offset(y: 4))
                .padding(.bottom, 4)

                if isRead {
                    Label(Copy.Reader.marked, systemImage: "checkmark.circle.fill")
                        .font(Typo.bodyBold)
                        .foregroundStyle(night ? Palette.onNight : Palette.onAccent)
                        .padding(.horizontal, 18).frame(height: 44)
                        .background(Capsule().fill(night ? Color(hex: 0x1E3A2B) : Color(hex: 0xD5F0E1)))
                        .overlay(Capsule().stroke(night ? Color.white.opacity(0.2) : Palette.edge, lineWidth: 2))
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                } else {
                    Button(action: markRead) {
                        Label(Copy.Reader.markRead, systemImage: "checkmark")
                    }
                    .buttonStyle(PrimaryButtonStyle(height: 50, radius: 18))
                    .frame(maxWidth: 260)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.75), value: isRead)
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
        .frame(height: 46)
        .padding(.vertical, 6)
    }
}

struct ReaderSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 22) {
            ScreenHeader(title: Copy.Reader.settings, tile: .close({ dismiss() }))
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.fontSize).font(Typo.bodyBold)
                HStack(spacing: 14) {
                    Text("ا").font(Typo.quran(16))
                    Slider(value: $model.settings.readerFontSize, in: 19...36, step: 1)
                    Text("ا").font(Typo.quran(30))
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.layout).font(Typo.bodyBold)
                Picker(Copy.Reader.layout, selection: Binding(get: { model.settings.readerLayout },
                                                             set: { model.settings.readerLayoutChoice = $0 })) {
                    Text(Copy.Reader.layoutVerses).tag(AppSettings.ReaderLayout.verses)
                    Text(Copy.Reader.layoutPages).tag(AppSettings.ReaderLayout.pages)
                }
                .pickerStyle(.segmented)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.theme).font(Typo.bodyBold)
                Picker(Copy.Reader.theme, selection: $model.settings.readerTheme) {
                    Text(Copy.Reader.themeAuto).tag(AppSettings.ReaderTheme.auto)
                    Text(Copy.Reader.themePaper).tag(AppSettings.ReaderTheme.paper)
                    Text(Copy.Reader.themeNight).tag(AppSettings.ReaderTheme.night)
                }
                .pickerStyle(.segmented)
            }
            Text(Copy.Reader.source).font(Typo.small).foregroundStyle(Palette.ink2)
            Spacer(minLength: 0)
        }
        .padding(24)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
