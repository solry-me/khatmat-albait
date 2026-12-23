import SwiftUI
import WirdCore

/// «سجلّك»: how far you've come. The streak large on the teal card the app keeps for progress (the
/// mushaf's and the lock's), over a bar of the month: the days read, and how many are left. Under it
/// the month itself (`MonthGrid`), where days read in a row join into one band and today's ring fills
/// with today's pages. Then Plus, offered with the same row as in Settings. Through Shawwal, Ramadan's
/// month comes first and Shawwal's under it: on Eid the month just lived must not give way to thirty
/// unlit days (r33).
///
/// It was a line of small text over a grid of separate discs (owner, 23 Dec 2026: "this screen can be
/// improved to allude progress a bit better. Its design is quite week").
struct RecordView: View {
    @State private var paywall = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The page's own height, so the sheet stops where it does (an empty half read as unfinished).
    /// Known before the sheet opens (`fitting`): one that grows out of its button (Home's streak) keeps
    /// the height it opened with, whatever it measures later.
    let height: CGFloat

    /// The page laid out off screen at the sheet's width, at the reader's own text size.
    static func fitting(_ model: AppModel) -> CGFloat {
        let page = RecordPage(openPlus: {}).environment(model).environment(\.layoutDirection, .rightToLeft)
        let host = UIHostingController(rootView: page)
        host.safeAreaRegions = []
        // iOS 26 insets a sheet that isn't full height by 8 pt a side.
        let width = UIScreen.main.bounds.width - 16
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height.rounded(.up)
    }

    var body: some View {
        ScrollView { RecordPage(openPlus: { paywall = true }) }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .plainPage()
            .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(height)])
            .environment(\.layoutDirection, .rightToLeft)
            .sheet(isPresented: $paywall) { PaywallView().paperSheet() }
    }
}

private struct RecordPage: View {
    @Environment(AppModel.self) private var model
    var openPlus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // A sheet, so no ✕: it closes with its handle.
            ScreenHeader(title: Copy.Record.title)
                .padding(.top, 22)
            progress
            months
            if model.isPremium {
                totals
            } else {
                GroupCard {
                    PlusRow(title: Copy.Record.unlock, subtitle: Copy.Record.unlockDetail, action: openPlus)
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 12)       // the sheet adds the home indicator's room
    }

    /// The month this card measures: this one, or through Shawwal the Ramadan just lived.
    private var lead: (name: String, start: DayKey, length: Int) {
        let h = model.hijri.date(for: model.today)
        if h.month == HijriDate.shawwal, let ramadan = model.hijri.ramadan(ofHijriYear: h.year) {
            return (title(HijriDate.ramadan, h.year), ramadan.start, ramadan.end.days(since: ramadan.start) + 1)
        }
        return (title(h.month, h.year), model.today.adding(days: 1 - h.day),
                model.hijri.monthLength(year: h.year, month: h.month))
    }

    private func title(_ month: Int, _ year: Int) -> String { "\(ArabicDate.monthName(month)) \(year.ar)" }

    private var progress: some View {
        let cream = Color(hex: 0xFFF6E3)
        let month = lead
        let end = month.start.adding(days: month.length - 1)
        let read = (0..<month.length).filter { model.state.days[month.start.adding(days: $0)]?.isComplete == true }.count
        let left = max(0, end.days(since: model.today) + (model.isWirdDone ? 0 : 1))
        let run = Copy.Record.run(model.streak)
        // A month that is over is measured, not counted down.
        // (None read: nothing to say, and a lone «٠» reads as a dot.)
        let tail = left > 0 ? Copy.Record.left(left) : read > 0 ? Copy.Home.progress(read, month.length) : ""
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if let number = run.number {
                    Text(number).font(Typo.display(64)).padding(.vertical, -16)      // Baloo's tall line box
                }
                Text(run.words).font(Typo.display(run.number == nil ? 30 : 22))
            }
            .lineLimit(1).minimumScaleFactor(0.5)
            SlimProgress(value: Double(read) / Double(max(1, month.length)))
                .padding(.top, 14)
            HStack(spacing: 12) {
                Text(verbatim: month.name)
                Spacer(minLength: 0)
                Text(tail)
            }
            .font(Typo.captionBold)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.top, 10)
        }
        .foregroundStyle(cream)
        .padding(.horizontal, 20).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frosted(radius: Metrics.heroRadius, tint: Palette.teal.opacity(0.94))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.streak(model.streak))
        .accessibilityValue(tail.isEmpty ? month.name : "\(month.name)، \(tail)")
    }

    /// This Hijri month, after Ramadan's while it is Shawwal.
    @ViewBuilder private var months: some View {
        let h = model.hijri.date(for: model.today)
        let first = model.today.adding(days: 1 - h.day)
        let length = model.hijri.monthLength(year: h.year, month: h.month)
        if h.month == HijriDate.shawwal, let ramadan = model.hijri.ramadan(ofHijriYear: h.year) {
            month(HijriDate.ramadan, start: ramadan.start, length: ramadan.end.days(since: ramadan.start) + 1)
            month(h.month, start: first, length: length, named: title(h.month, h.year))
        } else {
            month(h.month, start: first, length: length)
        }
    }

    /// A Hijri month: a display panel. The first is the one the card above names, so only one under
    /// it carries its name.
    private func month(_ month: Int, start: DayKey, length: Int, named: String? = nil) -> some View {
        let days = (0..<length).map { start.adding(days: $0) }
        return VStack(alignment: .leading, spacing: 14) {
            if let named {
                Text(verbatim: named).font(Typo.display(17)).foregroundStyle(Palette.ink)
            }
            MonthGrid(firstWeekday: start.weekday, days: days.enumerated().map { i, day in
                let state = mark(day), today = day == model.today, later = day > model.today
                return MonthGrid.Day(
                    number: i + 1, mark: state, today: today, later: later,
                    progress: today && model.targetToday > 0 ? model.todayRecord.progress : nil,
                    // The month genitive after a day number: «١ ذي القعدة» (r38, r42).
                    label: "\((i + 1).ar) \(ArabicDate.monthName(month, genitive: true))",
                    value: dayValue(state, today: today, later: later, hadGoal: (model.state.days[day]?.target ?? 0) > 0))
            })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    /// A past day with no goal (before the app, or nothing set) says nothing: «لم يكتمل» there
    /// told VoiceOver of misses that never were (r40 #3).
    private func dayValue(_ mark: MonthGrid.Mark, today: Bool, later: Bool, hadGoal: Bool) -> String {
        let state: String
        switch mark {
        case .done: state = Copy.Record.complete
        case .paused: state = Copy.Record.paused
        case .quiet:
            if later { state = Copy.Record.future }
            else if hadGoal || today { state = Copy.Record.incomplete }
            else { return "" }
        }
        return today ? Copy.Record.today(state) : state
    }

    /// Lit once its reading was completed; a quiet disc if the plan was paused; otherwise only its number.
    private func mark(_ day: DayKey) -> MonthGrid.Mark {
        if model.state.days[day]?.isComplete == true { return .done }
        if model.state.pausedDays.contains(day) { return .paused }
        return .quiet
    }

    /// The header already says today's streak: the longest only shows when it is a different number.
    /// Days done are out of the days so far, and khatmahs come in once there is one (a lone «٠» read as a
    /// dot, and «لا ختمة بعد» over «ختمات» as a riddle).
    private var numbers: [(label: String, value: String)] {
        let s = model.state
        let longest = s.longestStreak()
        // Days with a goal, not counting a paused day left unfinished (it was a rest, r31).
        let tracked = s.days.filter { $0.value.isComplete || ($0.value.target > 0 && !s.pausedDays.contains($0.key)) }.count
        let done = s.days.values.filter(\.isComplete).count
        var items: [(label: String, value: String)] = []
        if longest > model.streak { items.append((Copy.Record.longest, Copy.Common.days(longest))) }
        items.append((Copy.Record.daysDone, tracked > done ? Copy.Home.progress(done, tracked) : done.ar))
        items.append((Copy.Record.pages, s.days.values.reduce(0) { $0 + $1.pages.count }.ar))
        if s.khatmahsCompleted > 0 { items.append((Copy.Record.khatmahs, s.khatmahsCompleted.ar)) }
        return items
    }

    /// Plus: the totals, as plain numbers in one display panel.
    private var totals: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 18) {
            ForEach(numbers, id: \.label) { item in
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
