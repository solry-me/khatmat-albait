import SwiftUI
import WirdCore

/// The way to the year from the record.
struct YearRow: View {
    @Environment(AppModel.self) private var model
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 14) {
                IconTile(symbol: "moon.fill", size: 44)
                Text(Copy.Year.title).font(Typo.display(18)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if !model.isPremium { Text(Copy.Paywall.plusShort).font(Typo.bodyBold).foregroundStyle(Palette.lilacInk) }
                Chevron()
            }
            .panel(padding: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .combine)
        .sheet(isPresented: $open) { YearSheet().paperSheet() }
        .task {
            guard ScreenshotMode.screen?.hasPrefix("year") == true else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            open = true
        }
    }
}

/// Plus in settings, with its own light, for whoever hasn't got it.
struct PlusRow: View {
    @Environment(AppModel.self) private var model
    @State private var open = false
    /// It stays under its own page until that has gone: gone the moment Plus came on, it took the page along, and
    /// with it «تمّ التفعيل» before it could be read; gone as the page began to close, the settings jumped behind it.
    @State private var stays = false

    var body: some View {
        if !model.isPremium || stays { row.transition(.inTurn) }
    }

    private var row: some View {
        Button { stays = true; open = true } label: {
            HStack(spacing: 14) {
                // The app's own face: a calendar here was the record's, two rows below.
                AppIconTile(size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    plusNamed(Copy.Paywall.title).font(Typo.display(18)).foregroundStyle(Palette.ink)
                    Text(Copy.Paywall.headline).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Chevron()
            }
            .panel(padding: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .sheet(isPresented: $open, onDismiss: { withAnimation(.easeOut(duration: 0.25).onceGone) { stays = false } }) {
            PaywallView().plusSheet()
        }
    }
}

/// «سنتك شهرًا بشهر»: a bar for each month reading reached, with its days. This month's is everyone's; the
/// ones before it come with Plus, and so do the day the khatmah would end at this pace, the weekdays that hold
/// and the totals. (First 365 squares, then twelve doors of the house: both had to be explained; owner, 23 Dec
/// 2026.)
struct YearSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var paywall = false

    var body: some View {
        let months = Insights.year(of: model.state, today: model.today, hijri: model.hijri).filter(\.begun)
        let shown = model.isPremium ? months : Array(months.suffix(1))
        FittedSheet(about: model.isPremium ? 760 : 420) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Year.title, subtitle: Copy.Year.summary(shown.reduce(0) { $0 + $1.lit }))
                    .padding(.top, 22).padding(.bottom, 6)
                if !months.isEmpty {
                    VStack(spacing: 18) {
                        ForEach(Array(months.reversed().enumerated()), id: \.offset) { i, month in
                            row(month, open: model.isPremium || i == 0)
                        }
                    }
                    .panel()
                }
                if model.isPremium {
                    ForecastRow().padding(16).frosted(radius: Metrics.heroRadius)
                    weekdays
                    numbers
                } else {
                    Button { paywall = true } label: { Text(Copy.Year.seeAll) }
                        .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $paywall) { PaywallView().plusSheet() }
    }

    /// Without Plus a month gone by keeps its name and says where its days are.
    private func row(_ month: Insights.Month, open: Bool) -> some View {
        let name = ArabicDate.monthName(month.month)
        let title = Text(name).font(Typo.display(17)).foregroundStyle(Palette.ink)
        let days = open ? Text(Copy.Year.read(month.lit, of: month.days.count)).font(Typo.ui(14)).foregroundStyle(Palette.ink2)
                        : Text(Copy.Paywall.plusShort).font(Typo.bodyBold).foregroundStyle(Palette.lilacInk)
        return VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title.fixedSize()
                    Spacer(minLength: 8)
                    days.fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    title
                    days
                }
            }
            // Without Plus no bar at all: an empty one said nothing was read.
            if open { KhatmahBar(fraction: month.part) }
        }
        .accessibilityElement(children: .combine)
    }

    /// Seven bars from Sunday: how much of each weekday's readings were completed.
    private var weekdays: some View {
        let days = Insights.weekdays(of: model.state, today: model.today)
        let best = days.map { $0.of > 0 ? Double($0.done) / Double($0.of) : 0 }.max() ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            Text(Copy.Year.weekdays).font(Typo.display(18)).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(0..<7, id: \.self) { i in
                    let part = days[i].of > 0 ? Double(days[i].done) / Double(days[i].of) : 0
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottom) {
                            Capsule().fill(Palette.well)
                            Capsule().fill(part == best && best > 0 ? Palette.palmDeep : Palette.palmDeep.opacity(0.45))
                                .frame(height: max(part > 0 ? 12 : 0, 92 * part))
                        }
                        .frame(height: 92)
                        Text(Copy.Record.weekdays[i]).font(Typo.caption).foregroundStyle(Palette.ink2)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Copy.Record.weekdayNames[i])
                    .accessibilityValue(Copy.Home.progress(days[i].done, days[i].of))
                }
            }
        }
        .padding(16)
        .frosted(radius: Metrics.heroRadius)
    }

    private var numbers: some View {
        let s = model.state
        var items: [(label: String, value: String)] = [(Copy.Record.longest, Copy.Common.days(max(s.longestStreak(), model.streak))),
                                                       (Copy.Record.pages, s.days.values.reduce(0) { $0 + $1.pages.count }.ar)]
        if s.khatmahsCompleted > 0 { items.append((Copy.Record.khatmahs, s.khatmahsCompleted.ar)) }
        // A third of the card is too narrow for a word of the largest text.
        let side = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                                                : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return side {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.value).font(Typo.display(22)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Text(item.label).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(18)
        .frosted(radius: Metrics.heroRadius)
    }
}

/// «بهذه الوتيرة، الختمة في ١٤ شوّال»: where the reading of the last two weeks leads. Without Plus it is
/// the question alone, and only once there is an answer to it. (The date stood there blurred: a smudge.)
struct ForecastRow: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false
    /// As in `PlusRow`: the question stays under the page it opened until that has gone.
    @State private var stays = false

    var body: some View {
        if let day = Insights.finish(of: model.state, today: model.today) {
            if model.isPremium && !stays {
                let date = model.hijriDayMonth(day)
                line(Copy.Year.forecast, Text(date).font(Typo.display(17)).foregroundStyle(Palette.ink))
            } else {
                Button { stays = true; paywall = true } label: {
                    line(Copy.Year.forecastAsk, HStack(spacing: 6) {
                        Text(Copy.Paywall.plusShort).font(Typo.bodyBold).foregroundStyle(Palette.lilacInk)
                        Chevron()
                    })
                    .contentShape(Rectangle())
                }
                .buttonStyle(FlatPressStyle())
                .sheet(isPresented: $paywall, onDismiss: { stays = false }) { PaywallView().plusSheet() }
            }
        } else if model.isPremium {
            Text(Copy.Year.forecastSoon).font(Typo.caption).foregroundStyle(Palette.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func line(_ words: String, _ value: some View) -> some View {
        let question = Text(words).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                question.fixedSize()
                Spacer(minLength: 8)
                value.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                question
                value
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// Whether there is anything to show, for a card that would draw a divider over it.
    @MainActor static func has(_ model: AppModel) -> Bool { Insights.finish(of: model.state, today: model.today) != nil }
}
