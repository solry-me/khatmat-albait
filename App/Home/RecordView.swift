import SwiftUI
import WirdCore

/// «سجلّك», built only from the shared pieces (design/CONSISTENCY.md): the screen header with the
/// sheet's close tile; the streak with the same star tile as Home's and Settings'; this Hijri month
/// as day tiles, lit saffron on each day whose reading was completed (the same tiles as the six
/// fasts of Shawwal); and Plus offered with the same row as in Settings.
struct RecordView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var paywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: Copy.Record.title, tile: .close({ dismiss() }))
                    .padding(.top, 22)
                streak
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
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
    }

    /// The streak, said the way Home and Settings say it, beside the streak's star tile.
    private var streak: some View {
        HStack(spacing: 14) {
            StreakIconTile(size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.Home.streak(model.streak)).font(Typo.display(22)).foregroundStyle(Palette.ink)
                Text(Copy.Record.lights).font(Typo.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// This Hijri month, one day tile a day: a display panel.
    private var month: some View {
        let h = model.hijriToday
        let length = model.hijri.monthLength(year: h.year, month: h.month)
        let first = model.today.adding(days: 1 - h.day)
        let days = (0..<length).map { first.adding(days: $0) }
        let started = model.state.days.keys.min()
        let doneCount = days.filter { $0 <= model.today && model.state.days[$0]?.isComplete == true }.count
        let monthName = ArabicDate.monthName(h.month)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text(verbatim: "\(monthName) \(h.year.ar)").font(Typo.display(17)).foregroundStyle(Palette.ink)
                Spacer(minLength: 8)
                if doneCount > 0 { CountPill(text: Copy.Record.doneIn(doneCount)) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    DayTile(number: i + 1, mark: mark(day, started: started), today: day == model.today)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: "\((i + 1).ar) \(monthName)"))
                        .accessibilityValue(model.state.days[day]?.isComplete == true ? Copy.Common.done : "")
                }
            }
            HStack(spacing: 16) {
                legend(Copy.Record.legendDone, .done)
                legend(Copy.Record.legendMissed, .open)
                legend(Copy.Record.legendToday, .later, today: true)
            }
            .accessibilityHidden(true)
        }
        .panel()
    }

    /// Done; missed (after the first day with a plan, not today, not paused); paused; or nothing yet.
    private func mark(_ day: DayKey, started: DayKey?) -> DayTile.Mark {
        let record = model.state.days[day]
        if record?.isComplete == true { return .done }
        if model.state.pausedDays.contains(day) { return .paused }
        let missed = day < model.today && record?.target != 0 && started.map { day >= $0 } == true
        return missed ? .open : .later
    }

    private func legend(_ label: String, _ mark: DayTile.Mark, today: Bool = false) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(mark == .done ? Palette.saffron : .clear)
                .overlay {
                    let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    if today { shape.strokeBorder(Palette.saffron, lineWidth: 2) }
                    else if mark == .open { shape.strokeBorder(Palette.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2])) }
                    else { shape.strokeBorder(Palette.saffron.edgeShade, lineWidth: 1.2) }
                }
                .frame(width: 13, height: 13)
            Text(label).font(Typo.small).foregroundStyle(Palette.ink2)
        }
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
