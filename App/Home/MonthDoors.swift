import SwiftUI
import WirdCore

/// A month as a door of the house, cut from Home's own painting at Isha: its vents take light as the month's
/// days are read, and once five days in six are, it opens and stays open (`Insights.Month`). It says over a
/// month what Home's door says over a day. (The year was first 365 little squares: "i dont like the whole 365
/// squares that light up", owner, 23 Dec 2026.)
struct MonthDoor: View {
    enum State: Equatable { case ahead, part(Double), open }
    let state: State
    let width: CGFloat
    var height: CGFloat { width * 1.2 }

    /// The door's tower in the square painting: from its left edge, from the vents down, this wide.
    private static let x: CGFloat = 0.165, y: CGFloat = 0.525, across: CGFloat = 0.27

    var body: some View {
        let side = width / Self.across
        let open = state == .open
        let lit: Double = { if case .part(let p) = state { return p } else { return open ? 1 : 0 } }()
        ZStack(alignment: .topLeading) {
            painting(Art.house(.isha), side)
            // The door tower's own vents, the fourth of the house's five from the right.
            painting("vents-dark-4", side).opacity(1 - lit)
            painting(Art.house(.isha, open: true), side).opacity(open ? 1 : 0)
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
        .compositingGroup()
        .saturation(state == .ahead ? 0.1 : 1)
        .brightness(state == .ahead ? 0.06 : 0)
        .opacity(state == .ahead ? 0.38 : 1)
        .clipShape(RoundedRectangle(cornerRadius: width * 0.2, style: .continuous))
        // Lamplight from the open door.
        .shadow(color: Color(hex: 0xE6A64A).opacity(open ? 0.45 : 0), radius: width * 0.12)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func painting(_ name: String, _ side: CGFloat) -> some View {
        Image(name).resizable().frame(width: side, height: side)
            .offset(x: -Self.x * side, y: -Self.y * side)
    }
}

extension Insights.Month {
    var door: MonthDoor.State { isOpen ? .open : begun ? .part(progress) : .ahead }
    var name: String { ArabicDate.monthName(month) }
}

extension AppModel {
    var thisMonth: Insights.Month { Insights.month(of: state, today: today, hijri: hijri) }
}

/// Home's card for this month's door: how many days are left before it opens, so a day not read is a day it
/// stays shut. Pressing it opens the year's doors.
struct MonthDoorCard: View {
    @Environment(AppModel.self) private var model
    @State private var open = false

    var body: some View {
        let month = model.thisMonth
        Button { open = true } label: {
            HStack(spacing: 16) {
                MonthDoor(state: month.door, width: 86)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(Copy.Doors.of(month.name)).font(Typo.display(20)).foregroundStyle(Palette.ink)
                        Spacer(minLength: 0)
                        Chevron()
                    }
                    Text(line(month)).font(Typo.ui(14)).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    KhatmahBar(fraction: month.progress).padding(.top, 10)
                    Text(month.isOpen ? Copy.Doors.lit(month.lit) : Copy.Doors.lit(month.lit, of: month.needed)).font(Typo.captionBold).foregroundStyle(Palette.ink)
                        .padding(.top, 8)
                }
                .multilineTextAlignment(.leading)
            }
            .panel(padding: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .combine)
        .sheet(isPresented: $open) { YearSheet().paperSheet() }
        .task {
            guard ScreenshotMode.screen?.hasPrefix("doors") == true else { return }
            try? await Task.sleep(for: .milliseconds(1800))
            open = true
        }
    }

    private func line(_ month: Insights.Month) -> String {
        month.isOpen ? Copy.Doors.stands : month.canOpen ? Copy.Doors.opens(in: month.left) : Copy.Doors.next
    }
}

/// The way to the year's doors from a page about something else (the record, settings).
struct DoorsRow: View {
    @Environment(AppModel.self) private var model
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 14) {
                MonthDoor(state: model.thisMonth.door, width: 44)
                VStack(alignment: .leading, spacing: 1) {
                    (model.isPremium ? Text(Copy.Doors.year) : plusNamed(Copy.Doors.yearPlus))
                        .font(Typo.display(18)).foregroundStyle(Palette.ink)
                    Text(Copy.Doors.yearLine).font(Typo.caption).foregroundStyle(Palette.ink2)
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
        .sheet(isPresented: $open) { YearSheet().paperSheet() }
    }
}

/// Plus in settings, with its own light.
struct PlusRow: View {
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 14) {
                IconTile(symbol: "door.left.hand.open", color: Palette.lilacButton, size: 44)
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
        .sheet(isPresented: $open) { PaywallView().nightSheet() }
    }
}

/// «أبواب السنة»: the twelve months' doors. This month's is everyone's; the ones already opened stay on show
/// with Plus, and so do the day the khatmah would end at this pace, the weekdays that hold and the totals.
struct YearSheet: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false

    var body: some View {
        let months = Insights.year(of: model.state, today: model.today, hijri: model.hijri)
        let now = model.hijri.date(for: model.today)
        let opened = months.filter(\.isOpen).count, lit = months.reduce(0) { $0 + $1.lit }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Doors.year, subtitle: Copy.Doors.summary(opened, days: lit))
                    .padding(.top, 22).padding(.bottom, 6)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 16) {
                    ForEach(Array(months.enumerated()), id: \.offset) { _, month in
                        let current = month.month == now.month && month.year == now.year
                        // A month gone by, kept with Plus: its door is there, unlit.
                        let kept = !model.isPremium && month.begun && !current
                        VStack(spacing: 6) {
                            MonthDoor(state: kept ? .ahead : month.door, width: 100)
                            Text(month.name).font(current ? Typo.captionBold : Typo.caption)
                                .foregroundStyle(current ? Palette.ink : Palette.ink2)
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Copy.Doors.of(month.name))
                        .accessibilityValue(kept ? Copy.Doors.withPlus : month.isOpen ? Copy.Doors.stands : Copy.Doors.lit(month.lit, of: month.needed))
                    }
                }
                if model.isPremium {
                    ForecastRow().padding(16).frosted(radius: Metrics.heroRadius)
                    weekdays
                    numbers
                } else {
                    Button { paywall = true } label: { Text(Copy.Doors.keepAll) }
                        .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $paywall) { PaywallView().nightSheet() }
    }

    /// Seven bars from Sunday: how much of each weekday's readings were completed.
    private var weekdays: some View {
        let days = Insights.weekdays(of: model.state, today: model.today)
        let best = days.map { $0.of > 0 ? Double($0.done) / Double($0.of) : 0 }.max() ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            Text(Copy.Doors.weekdays).font(Typo.display(18)).foregroundStyle(Palette.ink)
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
                line(Copy.Doors.forecast, Text(date).font(Typo.display(17)).foregroundStyle(Palette.ink))
            } else {
                Button { paywall = true } label: {
                    line(Copy.Doors.forecastAsk, HStack(spacing: 6) {
                        Text(Copy.Paywall.plusShort).font(Typo.bodyBold).foregroundStyle(Palette.lilacInk)
                        Chevron()
                    })
                    .contentShape(Rectangle())
                }
                .buttonStyle(FlatPressStyle())
                .sheet(isPresented: $paywall) { PaywallView().nightSheet() }
            }
        } else if model.isPremium {
            Text(Copy.Doors.forecastSoon).font(Typo.caption).foregroundStyle(Palette.ink2)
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
