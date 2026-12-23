import SwiftUI
import WirdCore

/// A year of reading as light: a row for each Hijri month, a small lamp for each day, lit when the day's
/// reading was completed. What Plus keeps. `shown` lights them one after another as it goes from 0 to 1.
struct YearOfLight: View, Animatable {
    let months: [Insights.Month]
    var shown: Double = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    private static let gapRatio: CGFloat = 0.34, rowRatio: CGFloat = 0.5
    private static let shape: CGFloat = (30 + 29 * gapRatio) / (12 + 11 * rowRatio)

    var body: some View {
        let total = Double(months.reduce(0) { $0 + $1.lit })
        let lamp = scheme == .dark ? Color(hex: 0xF0D08C) : Color(hex: 0xE9A72F)
        let rest = Palette.ink.opacity(scheme == .dark ? 0.13 : 0.11), missed = Palette.ink.opacity(scheme == .dark ? 0.26 : 0.22)
        Canvas { context, size in
            let cell = size.width / (30 + 29 * Self.gapRatio)
            let gap = cell * Self.gapRatio, line = cell * (1 + Self.rowRatio)
            var lit = 0.0
            for (row, month) in months.enumerated() {
                for (d, light) in month.days.enumerated() {
                    // The first of the month on the right.
                    let x = size.width - cell - CGFloat(d) * (cell + gap)
                    let box = CGRect(x: x, y: CGFloat(row) * line, width: cell, height: cell)
                    let shape = Path(roundedRect: box, cornerRadius: cell * 0.34, style: .continuous)
                    switch light {
                    case .lit:
                        lit += 1
                        let reached: Double = shown * (total + 14) - lit
                        let on: Double = min(1, max(0, reached) / 14)
                        context.fill(shape, with: .color(rest))
                        if on > 0 { context.fill(shape, with: .color(lamp.opacity(on))) }
                        if withoutColour, on >= 1 {
                            context.fill(Path(ellipseIn: box.insetBy(dx: cell * 0.34, dy: cell * 0.34)), with: .color(Palette.onAccent))
                        }
                    case .missed: context.fill(shape, with: .color(missed))
                    case .paused: context.stroke(Path(roundedRect: box.insetBy(dx: 0.6, dy: 0.6), cornerRadius: cell * 0.3), with: .color(missed), lineWidth: 1.2)
                    case .ahead, .none: context.fill(shape, with: .color(rest))
                    }
                }
            }
        }
        .aspectRatio(Self.shape, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(Copy.Year.title)
        .accessibilityValue(Copy.Year.litDays(months.reduce(0) { $0 + $1.lit }))
    }
}

extension Insights {
    /// A year as it could look, for someone who has none yet (always labelled «مثال»): most days lit, a
    /// few missed, as a real one is.
    static let example: [Month] = {
        var seed: UInt64 = 1448
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 33) / Double(1 << 31)
        }
        return (0..<12).map { m in
            Month(year: 1448, month: m + 1, days: (0..<(m % 2 == 0 ? 30 : 29)).map { _ in next() < (m < 2 ? 0.72 : 0.9) ? .lit : .missed })
        }
    }()
}

/// What Plus is, before any price: the year on a card, its lamps coming on, then what else it brings. Setup's
/// last step and the paywall share it.
struct PlusPitch: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.shortStep) private var short
    @State private var shown = 0.0

    var body: some View {
        let own = Insights.year(of: model.state, today: model.today, hijri: model.hijri)
        // Your own year once it has something to show; until then what a year becomes, and it says so.
        let real = own.reduce(0) { $0 + $1.lit } >= 60
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Copy.Year.title).font(Typo.display(20)).foregroundStyle(Palette.ink)
                    Spacer(minLength: 8)
                    Text(real ? Copy.Year.yours : Copy.Year.example).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                YearOfLight(months: real ? own : Insights.example, shown: shown)
            }
            .padding(16)
            .frosted(radius: 30)
            VStack(alignment: .leading, spacing: short ? 7 : 10) {
                ForEach((FeatureFlags.lock ? [Copy.Paywall.benefitApps] : [])
                        // The year itself is the picture above: said again it only pushed the rest out of sight.
                        + [Copy.Paywall.benefitForecast, Copy.Paywall.benefitRhythm, Copy.Paywall.benefitCircles], id: \.self) { line in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Palette.lilacInk)
                            .accessibilityHidden(true)
                        Text(line).font(Typo.ui(16, .bold)).foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 6)
        }
        .onAppear {
            guard !reduceMotion, ScreenshotMode.screen == nil else { shown = 1; return }
            withAnimation(.easeInOut(duration: 2.6).delay(0.35)) { shown = 1 }
        }
    }
}

/// Plus's own light over the page: its lilac falling from the top, breathing as the ground does on Home.
struct PlusGlow: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        LinearGradient(stops: [.init(color: Palette.lilac.opacity(scheme == .dark ? 0.42 : 0.5), location: 0),
                               .init(color: Palette.lilac.opacity(scheme == .dark ? 0.16 : 0.2), location: 0.45),
                               .init(color: Palette.lilac.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
            .frame(height: 430)
            .breathes()
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The year in small, where it is wanted: under the record's month, on Home after a finished day, in
/// settings. Free, it holds this month's real lamps and the year waiting; it opens Plus. With Plus it opens
/// the year itself.
struct YearCard: View {
    @Environment(AppModel.self) private var model
    /// Said under the name; nil for the plain card.
    var line: String?
    /// «ليس الآن», where the card came uninvited.
    var dismiss: (() -> Void)?
    var surface: CGFloat = 26
    /// A row, the year in small at its end: a way in, where the page is about something else.
    var small = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if small && !typeSize.isAccessibilitySize { row } else { full }
            if let dismiss {
                Button(Copy.Year.notNow, action: dismiss).buttonStyle(QuietButtonStyle()).frame(maxWidth: .infinity)
                    .padding(.vertical, -8)
            }
        }
        .padding(16)
        .frosted(radius: surface)
        .sheet(isPresented: $open) {
            if model.isPremium { YearSheet().paperSheet() } else { PaywallView().paperSheet() }
        }
    }

    private var lamps: YearOfLight { YearOfLight(months: Insights.year(of: model.state, today: model.today, hijri: model.hijri)) }

    private var name: some View {
        (model.isPremium ? Text(Copy.Year.title) : plusNamed(Copy.Year.titlePlus))
            .font(Typo.display(18)).foregroundStyle(Palette.ink)
    }

    private var row: some View {
        Button { open = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    name.lineLimit(1).minimumScaleFactor(0.75)
                    if let line { Text(line).font(Typo.caption).foregroundStyle(Palette.ink2) }
                }
                Spacer(minLength: 4)
                lamps.frame(width: 112).accessibilityHidden(true)
                Chevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }

    private var full: some View {
        Button { open = true } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        name
                        if let line {
                            Text(line).font(Typo.caption).foregroundStyle(Palette.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 8)
                    Chevron()
                }
                lamps
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

/// «سنة من نور», with Plus: the year large, what it adds up to, where the pace of late leads, and the
/// weekdays that hold.
struct YearSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0.0

    var body: some View {
        let months = Insights.year(of: model.state, today: model.today, hijri: model.hijri)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: Copy.Year.title).padding(.top, 22).padding(.bottom, 4)
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        let lit = months.reduce(0) { $0 + $1.lit }
                        Text(lit.ar).font(Typo.display(54)).padding(.vertical, -12)
                        Text(Copy.Year.litNoun(lit)).font(Typo.display(20))
                    }
                    .foregroundStyle(Palette.ink)
                    .accessibilityElement(children: .combine)
                    HStack(alignment: .top, spacing: 10) {
                        YearOfLight(months: months, shown: shown)
                    }
                    if let first = months.first, let last = months.last {
                        HStack {
                            Text(verbatim: "\(ArabicDate.monthName(first.month)) \(first.year.ar)")
                            Spacer()
                            Text(verbatim: "\(ArabicDate.monthName(last.month)) \(last.year.ar)")
                        }
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                    }
                }
                .padding(18)
                .frosted(radius: Metrics.heroRadius)
                ForecastRow()
                    .padding(16)
                    .frosted(radius: Metrics.heroRadius)
                weekdays
                numbers
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            guard !reduceMotion, ScreenshotMode.screen == nil else { shown = 1; return }
            withAnimation(.easeInOut(duration: 2.2).delay(0.3)) { shown = 1 }
        }
    }

    /// Seven bars from Sunday: how much of each weekday's readings were completed.
    private var weekdays: some View {
        let days = Insights.weekdays(of: model.state, today: model.today)
        let best = days.map { $0.of > 0 ? Double($0.done) / Double($0.of) : 0 }.max() ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            Text(Copy.Year.weekdays).font(Typo.display(18)).foregroundStyle(Palette.ink)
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
        return HStack(alignment: .top, spacing: 12) {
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

    var body: some View {
        if let day = Insights.finish(of: model.state, today: model.today) {
            if model.isPremium {
                let date = model.hijriDayMonth(day)
                line(Copy.Year.forecast, Text(date).font(Typo.display(17)).foregroundStyle(Palette.ink))
            } else {
                Button { paywall = true } label: {
                    line(Copy.Year.forecastAsk, HStack(spacing: 6) {
                        Text(Copy.Paywall.plusShort).font(Typo.bodyBold).foregroundStyle(Palette.lilacInk)
                        Chevron()
                    })
                    .contentShape(Rectangle())
                }
                .buttonStyle(FlatPressStyle())
                .sheet(isPresented: $paywall) { PaywallView().paperSheet() }
            }
        } else if model.isPremium {
            Text(Copy.Year.forecastSoon).font(Typo.caption).foregroundStyle(Palette.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func line(_ words: String, _ value: some View) -> some View {
        HStack(spacing: 8) {
            Text(words).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
            Spacer(minLength: 8)
            value
        }
        .accessibilityElement(children: .combine)
    }

    /// Whether there is anything to show, for a card that would draw a divider over it.
    @MainActor static func has(_ model: AppModel) -> Bool { Insights.finish(of: model.state, today: model.today) != nil }
}
