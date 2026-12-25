import SwiftUI
import WirdCore

/// The way from the record to the months before this one, which come with Plus: without it, to the page about Plus.
struct YearRow: View {
    @Environment(AppModel.self) private var model
    @State private var open = false
    @State private var paywall = false
    /// As in `PlusRow`: it stays what it was until the page it opened has gone.
    @State private var stays = false

    var body: some View {
        let plus = model.isPremium && !stays
        Button { if plus { open = true } else { stays = true; paywall = true } } label: {
            HStack(spacing: 12) {
                IconTile(symbol: "moon.fill", size: 40)
                Text(Copy.Year.title).font(Typo.display(18)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if !plus { Text(Copy.Paywall.plusShort).font(Typo.bodyBold).foregroundStyle(Palette.lilacInk) }
                Chevron()
            }
            .panel()
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .combine)
        .sheet(isPresented: $open) { YearSheet().paperSheet() }
        .sheet(isPresented: $paywall, onDismiss: { stays = false }) { PaywallView().plusSheet() }
        .task {
            guard ScreenshotMode.screen?.hasPrefix("year") == true else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            if model.isPremium { open = true } else { paywall = true }
        }
    }
}

/// «سنتك شهرًا بشهر»: the record's own calendar for every month reading reached, the latest first. (It was bars, totals and
/// a chart of the weekdays: "genuinely wtf is this screen that pops up", 26 Dec 2026.)
struct YearSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.cardGap) {
                ScreenHeader(title: Copy.Year.title).onSheet(over: Metrics.cardGap)
                ForEach(months, id: \.start) { m in
                    MonthCard(month: m.month, start: m.start, length: m.length, named: "\(ArabicDate.monthName(m.month)) \(m.year.ar)")
                }
            }
            .sheetMargins()
        }
        .scrollIndicators(.hidden)
        .plainPage()
        .presentationDetents([.large])
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var months: [(month: Int, year: Int, start: DayKey, length: Int)] {
        var next = model.today.adding(days: 1 - model.hijri.date(for: model.today).day), out: [(Int, Int, DayKey, Int)] = []
        for (i, m) in Insights.year(of: model.state, today: model.today, hijri: model.hijri).filter(\.begun).reversed().enumerated() {
            if i > 0 { next = next.adding(days: -m.days.count) }
            out.append((m.month, m.year, next, m.days.count))
        }
        return out.map { (month: $0.0, year: $0.1, start: $0.2, length: $0.3) }
    }
}
