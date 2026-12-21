import SwiftUI
import WirdCore

/// «سجلّك», built only from the shared pieces (design/CONSISTENCY.md): the screen's header (a sheet,
/// so no ✕: it closes with its handle); then one panel, this Hijri month, titled with one line
/// saying what lights it; the streak in plain words under the screen's title (no pill: facts are
/// text); a
/// day tile for each day, lit on each day whose reading was completed (the same tiles as the six
/// fasts of Shawwal); and Plus offered with the same row as in Settings. Through Shawwal, Ramadan's
/// panel comes first, with the line, and Shawwal's under it: on Eid the month just
/// lived must not give way to thirty unlit days (r33).
struct RecordView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var paywall = false
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @ScaledMetric(relativeTo: .title) private var dayHeight: CGFloat = 42

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // The live streak is the record's, not a month's: through Shawwal it runs across
                // both months, so it sits under the title, above them (r36).
                ScreenHeader(title: Copy.Record.title,
                             subtitle: model.streak > 0 ? Copy.Home.streak(model.streak) : nil)
                    .padding(.top, 22)
                months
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
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $paywall) { PaywallView().paperSheet() }
    }

    /// This Hijri month, after Ramadan's while it is Shawwal.
    @ViewBuilder private var months: some View {
        let h = model.hijri.date(for: model.today)
        let first = model.today.adding(days: 1 - h.day)
        let length = model.hijri.monthLength(year: h.year, month: h.month)
        if h.month == HijriDate.shawwal, let ramadan = model.hijri.ramadan(ofHijriYear: h.year) {
            month(HijriDate.ramadan, year: h.year, start: ramadan.start,
                  length: ramadan.end.days(since: ramadan.start) + 1, lead: true)
            month(h.month, year: h.year, start: first, length: length, lead: false)
        } else {
            month(h.month, year: h.year, start: first, length: length, lead: true)
        }
    }

    /// A Hijri month: a display panel. Only lit days draw the eye, so it needs no legend. The lead
    /// panel carries the line saying what lights a day; one under it only its name.
    private func month(_ month: Int, year: Int, start: DayKey, length: Int, lead: Bool) -> some View {
        let days = (0..<length).map { start.adding(days: $0) }
        let monthName = ArabicDate.monthName(month)
        // Leave room for the inline pause symbol, including two-digit dates at AX sizes.
        let columns = differentiate
            ? [GridItem(.adaptive(minimum: dayHeight * 1.4), spacing: 4)]
            : Array(repeating: GridItem(.flexible(), spacing: 4), count: 6)
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(monthName) \(year.ar)").font(Typo.display(17)).foregroundStyle(Palette.ink)
                    if lead {
                        Text(Copy.Record.lights).font(Typo.caption).foregroundStyle(Palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    let state = mark(day)
                    let today = day == model.today
                    let later = day > model.today
                    DayTile(number: i + 1, mark: state, today: today, later: later,
                            stretch: differentiate, size: differentiate ? dayHeight : 42)
                        .accessibilityElement(children: .ignore)
                        // The month genitive after a day number: «١ ذي القعدة» (r38, r42).
                        .accessibilityLabel(Text(verbatim: "\((i + 1).ar) \(ArabicDate.monthName(month, genitive: true))"))
                        .accessibilityValue(dayValue(state, today: today, later: later,
                                                     hadGoal: (model.state.days[day]?.target ?? 0) > 0))
                }
            }
        }
        .panel()
    }

    /// A past day with no goal (before the app, or nothing set) says nothing: «لم يكتمل» there
    /// told VoiceOver of misses that never were (r40 #3).
    private func dayValue(_ mark: DayTile.Mark, today: Bool, later: Bool, hadGoal: Bool) -> String {
        let state: String
        switch mark {
        case .done: state = Copy.Record.complete
        case .paused: state = Copy.Record.paused
        case .quiet, .open:
            if later { state = Copy.Record.future }
            else if hadGoal || today { state = Copy.Record.incomplete }
            else { return "" }
        }
        return today ? Copy.Record.today(state) : state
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
        // The header already says today's streak: the longest only shows when it is a different
        // number, days done are out of the days so far, and no khatmah yet is said in words (a
        // lone «٠» read as a dot): r29.
        let longest = s.longestStreak()
        // Days with a goal, not counting a paused day left unfinished (it was a rest, r31).
        let tracked = s.days.filter { $0.value.isComplete || ($0.value.target > 0 && !s.pausedDays.contains($0.key)) }.count
        let done = s.days.values.filter(\.isComplete).count
        var items: [(label: String, value: String)] = []
        if longest > model.streak { items.append((Copy.Record.longest, Copy.Common.days(longest))) }
        items.append((Copy.Record.daysDone, tracked > done ? Copy.Home.progress(done, tracked) : done.ar))
        items.append((Copy.Record.pages, s.days.values.reduce(0) { $0 + $1.pages.count }.ar))
        items.append((Copy.Record.khatmahs, s.khatmahsCompleted > 0 ? s.khatmahsCompleted.ar : Copy.Record.noKhatmahYet))
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 18) {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: 1) {
                    // A number large; words (no khatmah yet) at body size.
                    let isNumber = item.value != Copy.Record.noKhatmahYet
                    Text(item.value).font(isNumber ? Typo.display(24) : Typo.bodyBold).foregroundStyle(Palette.ink)
                        .frame(minHeight: isNumber ? nil : 34, alignment: .bottomLeading)
                    Text(item.label).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .panel(padding: 18)
    }
}
