import SwiftUI
import WirdCore

/// The mushaf, page by page, right to left. A page counts as read when the user taps
/// «قرأتُ هذه الصفحة», or moves on after spending at least `autoReadSeconds` on it.
struct ReaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var visiblePage: Int?
    @State private var arrivedAt = Date()
    @State private var showSettings = false

    static let autoReadSeconds: TimeInterval = 20

    private var night: Bool { model.settings.readerIsNight(system: colorScheme) }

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
        .background((night ? Color(Palette.pageNight) : Palette.paper).ignoresSafeArea())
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
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet().presentationDetents([.height(320)]).paperSheet(Palette.card) }
    }

    private func topBar(page: Int) -> some View {
        let quran = model.quran
        let sura = quran.headerSura(ofPage: page)
        let ink = night ? Color(Palette.pageNightInk) : Palette.ink
        return VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(Copy.Reader.sura(sura.name)).font(Typo.display(20)).foregroundStyle(ink)
                Spacer()
                Text("\(Copy.Reader.juz(quran.juz(ofPage: page))) · \(Copy.Reader.page(page))")
                    .font(Typo.caption).foregroundStyle(ink.opacity(0.6))
                Button { showSettings = true } label: {
                    Image(systemName: "textformat.size").font(.system(size: 15, weight: .semibold)).foregroundStyle(ink.opacity(0.7))
                        .frame(width: 34, height: 34)
                }
                .accessibilityLabel(Copy.Reader.fontSize)
            }
            HStack(spacing: 10) {
                Text(Copy.Home.wirdLabel).font(Typo.small).foregroundStyle(ink.opacity(0.6))
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(ink.opacity(0.1))
                        Capsule().fill(Palette.dawn).frame(width: geo.size.width * model.todayRecord.progress)
                    }
                }
                .frame(height: 4)
                .animation(.spring(response: 0.5), value: model.todayRecord.progress)
                Text(Copy.Reader.todayCounter(model.pagesReadToday, model.targetToday))
                    .font(Typo.small.weight(.semibold)).foregroundStyle(ink.opacity(0.7))
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 6)
        .padding(.bottom, 8)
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
        ScrollView(.vertical) {
            VStack(spacing: 12) {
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
                    Text(page.ar)
                        .font(Typo.naskh(17))
                        .foregroundStyle(Color(style.ink).opacity(0.5))
                        .padding(.top, 8)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
                .background(Color(night ? Palette.pageNight : Palette.pagePaper),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay { SpineShade(page: page, night: night) }
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(night ? Color.white.opacity(0.06) : Palette.line, lineWidth: 1))

                Button(action: markRead) {
                    Label(isRead ? Copy.Reader.marked : Copy.Reader.markRead, systemImage: isRead ? "checkmark.circle.fill" : "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(isRead ? gold : (night ? Color(Palette.pageNight) : Palette.paper))
                        .padding(.horizontal, 22).padding(.vertical, 12)
                        .background(isRead ? gold.opacity(0.14) : (night ? Color(Palette.pageNightInk) : Palette.ink), in: Capsule())
                }
                .disabled(isRead)
                .sensoryFeedback(.success, trigger: isRead)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
        }
        .scrollIndicators(.hidden)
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

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text(Copy.Reader.fontSize).font(Typo.bodyBold)
                HStack(spacing: 14) {
                    Text("ا").font(Typo.quran(16))
                    Slider(value: $model.settings.readerFontSize, in: 19...36, step: 1)
                    Text("ا").font(Typo.quran(30))
                }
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
