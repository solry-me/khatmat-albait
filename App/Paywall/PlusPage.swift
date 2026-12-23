import SwiftUI
import WirdCore

/// The page that offers Plus, in setup and on its own: four coloured tiles, each showing the real thing it
/// brings with its icon, and no painting. What a tile shows is the reader's own wherever the record has it, and
/// is marked «مثال» where it doesn't yet. (Before, 23 Dec 2026: 365 squares, "it looks bad as a card in
/// general"; then a street of lit houses, "5 open doors??? what exactly is it supposed to mean". Icons that
/// "allude what they do" are the owner's ask.)
struct PlusPage<Top: View, Foot: View>: View {
    @ViewBuilder let top: Top
    @ViewBuilder let foot: Foot
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                scrolling
            } else {
                // The tallest tiles the phone has room for; the words, the prices and the terms are never
                // squeezed. Where even the shortest don't fit, the page scrolls.
                ViewThatFits(in: .vertical) {
                    page(tile: 186)
                    page(tile: 164)
                    page(tile: 142)
                    page(tile: 120)
                    page(tile: 106)
                    scrolling
                }
            }
        }
        .background { PlusGlow() }
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var scrolling: some View {
        ScrollView { page(tile: 142) }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
    }

    private func page(tile: CGFloat) -> some View {
        VStack(spacing: 0) {
            top
            Text(Copy.Paywall.headline).font(Typo.display(tile > 130 ? 30 : 26)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, tile > 150 ? 14 : 4)
                .padding(.horizontal, Metrics.gutter)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: tile > 130 ? 14 : 8).frame(maxHeight: 26)
            PlusTiles(height: tile).padding(.horizontal, Metrics.gutter)
            Spacer(minLength: 14)
            foot
        }
    }
}

/// Plus's own light, falling from the top of the page and breathing as the light under Home's house does.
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

/// What Plus brings, each shown: the day the khatmah ends, the weekday that holds, the year by its months, and
/// the houses.
private struct PlusTiles: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let height: CGFloat

    private static let teal = Color(hex: 0x7FB5AE), green = Color(hex: 0x8CC79C), amber = Color(hex: 0xEDB04A),
                       lilac = Color(hex: 0xBBA9E0), clay = Color(hex: 0xE08A62)
    private var small: Bool { height < 130 }

    var body: some View {
        let side = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        VStack(spacing: 12) {
            if FeatureFlags.lock { lock }
            side { finish; weekday }
            side { year; houses }
        }
    }

    // MARK: The tiles

    private var finish: some View {
        let day = Insights.expectedFinish(of: model.state, scheduled: model.settings.scheduledGoal, today: model.today)
        let h = model.hijri.date(for: day)
        return tile("calendar.badge.checkmark", Self.teal, Copy.Paywall.benefitForecast) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(h.day.ar).font(Typo.display(small ? 34 : 48))
                Text(ArabicDate.monthName(h.month)).font(Typo.display(small ? 17 : 22))
            }
        }
    }

    private var weekday: some View {
        let days = Insights.weekdays(of: model.state, today: model.today)
        let best = days.indices.filter { days[$0].of >= 2 && days[$0].done > 0 }
            .max { Double(days[$0].done) / Double(days[$0].of) < Double(days[$1].done) / Double(days[$1].of) }
        return tile("chart.bar.fill", Self.green, Copy.Paywall.benefitRhythm, example: best == nil) {
            Text(Copy.Record.weekdayNames[best ?? 5]).font(Typo.display(small ? 28 : 36))
        }
    }

    private var year: some View {
        let begun = Insights.year(of: model.state, today: model.today, hijri: model.hijri).filter(\.begun)
        let own = begun.count >= 3
        let rows = own ? begun.suffix(3).map { MonthPart(month: $0.month, part: $0.part) } : exampleMonths
        return tile("moon.fill", Self.amber, Copy.Year.title, example: !own) {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: small ? 3 : 7) {
                ForEach(rows.suffix(small ? 2 : 3)) { row in
                    GridRow {
                        Text(ArabicDate.monthName(row.month)).font(Typo.ui(small ? 11 : 12.5, .bold)).lineLimit(1).minimumScaleFactor(0.7)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Palette.onAccent.opacity(0.16))
                                Capsule().fill(Palette.onAccent).frame(width: max(7, geo.size.width * row.part))
                            }
                        }
                        .frame(height: 7)
                    }
                }
            }
        }
    }

    private struct MonthPart: Identifiable {
        let month: Int, part: Double
        var id: Int { month }
    }

    /// This month and the two before it, for a record too short to show its own.
    private var exampleMonths: [MonthPart] {
        let now = model.hijri.date(for: model.today).month
        return [MonthPart(month: (now + 9) % 12 + 1, part: 0.72),
                MonthPart(month: (now + 10) % 12 + 1, part: 0.86),
                MonthPart(month: now, part: 1)]
    }

    private var houses: some View {
        tile("house.fill", Self.lilac, Copy.Paywall.benefitCircles) {
            let size: CGFloat = small ? 36 : 50
            HStack(spacing: -size * 0.24) {
                ForEach([AvatarKind.jaddah, .baba, .daughter], id: \.self) { kind in
                    Image(kind.asset).resizable().scaledToFill()
                        .frame(width: size, height: size).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Self.lilac, lineWidth: 2.5).padding(-2.5))
                }
            }
        }
    }

    /// Once the lock ships: words enough on their own.
    private var lock: some View {
        HStack(spacing: 12) {
            chip("lock.fill")
            Text(Copy.Paywall.benefitApps).font(Typo.display(16)).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Palette.onAccent)
        .padding(.horizontal, 14).padding(.vertical, small ? 8 : 12)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Self.clay))
        .accessibilityElement(children: .combine)
    }

    private func chip(_ symbol: String) -> some View {
        IconTile(symbol: symbol, color: .white.opacity(0.35), size: small ? 28 : 38)
    }

    private func tile(_ symbol: String, _ color: Color, _ words: String, example: Bool = false,
                      @ViewBuilder shows: () -> some View) -> some View {
        let large = typeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                chip(symbol)
                Spacer(minLength: 4)
                if example { Text(Copy.Paywall.example).font(Typo.small).opacity(0.75) }
            }
            Spacer(minLength: large ? 10 : 2)
            shows()
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: large ? 10 : 2)
            Text(words).font(Typo.display(small ? 14 : 16))
                .lineLimit(large ? nil : 1).minimumScaleFactor(large ? 1 : 0.7)
        }
        .foregroundStyle(Palette.onAccent)
        .padding(.horizontal, 14)
        .padding(.top, small ? 9 : 14).padding(.bottom, small ? 7 : 11)
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: large ? nil : height, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(color))
        .accessibilityElement(children: .combine)
    }
}
