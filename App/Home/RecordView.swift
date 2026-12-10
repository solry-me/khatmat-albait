import SwiftUI
import WirdCore

/// «سجلّك»: the streak, then this Hijri month as a calendar where each day whose reading was
/// completed lights up in saffron, a missed day is dashed and today is ringed. Days run ١ to the
/// month's end in order, so the numbers read like a calendar. The streak and the month are free;
/// the totals are a Plus tool, offered in one row instead of a locked tile for each.
struct RecordView: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(Copy.Record.title).font(Typo.display(30)).foregroundStyle(Palette.ink)
                streak
                month
                if model.isPremium { totals } else { unlockRow }
            }
            .padding(22)
        }
        .scrollIndicators(.hidden)
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
    }

    /// The streak's number in the Najdi star (the same star as on Home's streak tile), and what lights the month.
    private var streak: some View {
        let n = model.streak
        return HStack(spacing: 14) {
            ZStack {
                StarShape().fill(Palette.saffron)
                StarShape().stroke(Palette.saffron.edgeShade, lineWidth: 3)
                Text(n.ar)
                    .font(Typo.display(n >= 100 ? 22 : 30))
                    .foregroundStyle(Palette.onAccent)
                    .padding(.top, 4)       // Baloo sits high in its line box
            }
            .frame(width: 74, height: 74)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.Record.streakWords(n)).font(Typo.display(22)).foregroundStyle(Palette.ink)
                Text(Copy.Record.lights).font(Typo.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.streak(n))
    }

    /// This Hijri month, one circle a day. A display panel: outlined, not raised.
    private var month: some View {
        let h = model.hijriToday
        let length = model.hijri.monthLength(year: h.year, month: h.month)
        let first = model.today.adding(days: 1 - h.day)
        let days = (0..<length).map { first.adding(days: $0) }
        let started = model.state.days.keys.min()
        let doneCount = days.filter { $0 <= model.today && model.state.days[$0]?.isComplete == true }.count
        let monthName = "\(ArabicDate.monthName(h.month)) \(h.year.ar)"
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: monthName).font(Typo.display(17)).foregroundStyle(Palette.ink)
                Spacer(minLength: 8)
                if doneCount > 0 {
                    Text(Copy.Record.doneIn(doneCount)).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 10) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    cell(day, number: i + 1, started: started, monthName: ArabicDate.monthName(h.month))
                }
            }
            HStack(spacing: 16) {
                legend(Copy.Record.legendDone) { Circle().fill(Palette.saffron) }
                legend(Copy.Record.legendMissed) {
                    Circle().strokeBorder(Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                }
                legend(Copy.Record.legendToday) { Circle().strokeBorder(Palette.saffron, lineWidth: 2.5) }
            }
            .accessibilityHidden(true)
        }
        .padding(16)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).strokeBorder(Palette.edge, lineWidth: 2))
    }

    private func cell(_ day: DayKey, number: Int, started: DayKey?, monthName: String) -> some View {
        let record = model.state.days[day]
        let isToday = day == model.today
        let done = record?.isComplete == true
        let paused = model.state.pausedDays.contains(day)
        let future = day > model.today
        // A missed day: after the first day with a plan, not today, not paused, and not done.
        let missed = !done && !paused && !isToday && !future && record?.target != 0 && started.map { day >= $0 } == true
        return Text(number.ar)
            .font(Typo.display(15))
            .foregroundStyle(done ? Palette.onAccent : (isToday ? Palette.ink : Palette.ink3))
            .padding(.top, 3)
            .frame(width: 42, height: 42)
            .background {
                if done {
                    Circle().fill(Palette.saffron).shadow(color: Palette.saffron.opacity(0.45), radius: 6)
                } else if paused {
                    Circle().fill(Palette.plaster)
                }
            }
            .overlay {
                if isToday {
                    Circle().strokeBorder(done ? Palette.saffron.edgeShade : Palette.saffron, lineWidth: 2.5)
                } else if missed {
                    Circle().strokeBorder(Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            .opacity(future ? 0.7 : 1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(number.ar) \(monthName)"))
            .accessibilityValue(done ? Copy.Common.done : "")
    }

    private func legend<Mark: View>(_ label: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 5) {
            mark().frame(width: 12, height: 12)
            Text(label).font(Typo.small).foregroundStyle(Palette.ink2)
        }
    }

    /// Plus: the totals, as plain numbers in one outlined panel (a display, not buttons).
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
        .padding(18)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).strokeBorder(Palette.edge, lineWidth: 2))
    }

    /// Free: one row that opens Plus (it opens something, so it ends with a chevron).
    private var unlockRow: some View {
        Button { paywall = true } label: {
            HStack(spacing: 12) {
                IconTile(symbol: "chart.bar.fill", color: Palette.lilac, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Record.unlock).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Text(Copy.Record.unlockDetail).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
            }
            .padding(14)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Palette.edge, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
