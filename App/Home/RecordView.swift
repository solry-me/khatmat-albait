import SwiftUI
import WirdCore

/// «سجلّك», built only from the shared pieces (design/CONSISTENCY.md), laid out like a Sukoon card:
/// the screen's header with the sheet's ✕ at its far end; then one panel, this Hijri month, titled
/// with one line saying what lights it and the streak as the one badge in its corner; a day tile for
/// each day, lit on each day whose reading was completed (the same tiles as the six fasts of
/// Shawwal); and Plus offered with the same row as in Settings.
struct RecordView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var paywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: Copy.Record.title, tile: .close({ dismiss() }))
                    .padding(.top, 22)
                month
                if model.isPremium {
                    totals
                } else {
                    GroupCard {
                        PlusRow(title: Copy.Record.unlock, subtitle: Copy.Record.unlockDetail) { paywall = true }
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(Palette.sheet.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
    }

    /// This Hijri month: a display panel. Only lit days draw the eye, so it needs no legend.
    private var month: some View {
        let h = model.hijriToday
        let length = model.hijri.monthLength(year: h.year, month: h.month)
        let first = model.today.adding(days: 1 - h.day)
        let days = (0..<length).map { first.adding(days: $0) }
        let monthName = ArabicDate.monthName(h.month)
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(monthName) \(h.year.ar)").font(Typo.display(17)).foregroundStyle(Palette.ink)
                    Text(Copy.Record.lights).font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if model.streak > 0 {
                    Badge(text: Copy.Home.streak(model.streak), tone: .light, star: true)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    DayTile(number: i + 1, mark: mark(day), today: day == model.today, later: day > model.today)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: "\((i + 1).ar) \(monthName)"))
                        .accessibilityValue(model.state.days[day]?.isComplete == true ? Copy.Common.done : "")
                }
            }
        }
        .panel()
    }

    /// Lit once its reading was completed; plaster if the plan was paused; otherwise quiet.
    private func mark(_ day: DayKey) -> DayTile.Mark {
        if model.state.days[day]?.isComplete == true { return .done }
        if model.state.pausedDays.contains(day) { return .paused }
        return .quiet
    }

    /// Plus: the totals, as plain numbers in one display panel.
    private var totals: some View {
        let s = model.state
        let items: [(label: String, value: String)] = [
            (Copy.Record.longest, Copy.Common.days(s.longestStreak())),
            (Copy.Record.daysDone, s.days.values.filter(\.isComplete).count.ar),
            (Copy.Record.pages, s.days.values.reduce(0) { $0 + $1.pages.count }.ar),
            (Copy.Record.khatmahs, s.khatmahsCompleted.ar),
        ]
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 18) {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.value).font(Typo.display(24)).foregroundStyle(Palette.ink)
                    Text(item.label).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .panel(padding: 18)
    }
}
