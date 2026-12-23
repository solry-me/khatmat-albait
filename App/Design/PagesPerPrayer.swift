import SwiftUI
import WirdCore

/// How many pages after each prayer, set prayer by prayer, none included: setup's plan and settings use
/// the same one (owner, 23 Dec 2026, of a plan that shared five pages out by itself: "what if you dont
/// wanna read 5, maybe 10 or none at all"). A daily goal is the sum of its prayers, so its total moves; a
/// khatmah's day is set by its finish, so a page moves from one prayer to another.
struct PagesPerPrayer: View {
    /// The day's pages in `PrayerSlot.obligatory` order.
    let split: [Int]
    let keepsTotal: Bool
    let change: ([Int]) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.shortStep) private var short

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                if i > 0 { DashedDivider() }
                row(i, slot)
            }
        }
        .padding(.vertical, -8)
        .panel(padding: 16)
        .sensoryFeedback(.selection, trigger: split)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: split)
    }

    private func row(_ i: Int, _ slot: PrayerSlot) -> some View {
        let pages = split[i], on = pages > 0
        let name = HStack(spacing: 12) {
            PrayerSky(slot: slot, side: short ? 40 : 46)
                .saturation(on ? 1 : 0.12).opacity(on ? 1 : 0.5)
                .glassRim(radius: 14)
            Text(Copy.Prayer.name(slot)).font(Typo.display(19)).foregroundStyle(on ? Palette.ink : Palette.ink2)
        }
        let amount = HStack(spacing: 0) {
            step("minus", i, by: -1)
            Text(on ? pages.ar : "–").font(Typo.display(25)).foregroundStyle(on ? Palette.ink : Palette.ink2)
                .contentTransition(.numericText())
                .frame(minWidth: 56)
                .padding(.top, on ? 4 : 0)      // Baloo sits high in its line box
            step("plus", i, by: 1)
        }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { name; amount }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 8) { name; Spacer(minLength: 0); amount }
            }
        }
        .padding(.vertical, short ? 5 : 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.afterPrayer(Copy.Prayer.name(slot)))
        .accessibilityValue(on ? Copy.Common.pages(pages) : Copy.Onboarding.noPages)
        .accessibilityAdjustableAction { direction in
            change(WirdPlanner.split(split, changing: i, by: direction == .increment ? 1 : -1, keepsTotal: keepsTotal))
        }
    }

    private func step(_ symbol: String, _ i: Int, by delta: Int) -> some View {
        let next = WirdPlanner.split(split, changing: i, by: delta, keepsTotal: keepsTotal)
        return Button { change(next) } label: {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold))
                .foregroundStyle(Palette.ink)
                .frame(width: 44, height: 44)
                .background(Palette.control, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(StepButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .disabled(next == split)
        .opacity(next == split ? 0.4 : 1)
    }
}

/// «١٤ صفحة في اليوم», the day's total over the prayers it is made of, and what it comes to.
struct DayTotal: View {
    let pages: Int
    var line: String?

    var body: some View {
        VStack(spacing: 2) {
            total
            if let line {
                Text(line).font(Typo.ui(16, .bold)).foregroundStyle(Palette.palmDeep)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3), value: line)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var total: some View {
        ZStack {
            let number = Text(pages.ar).font(Typo.display(54)).contentTransition(.numericText())
                .padding(.vertical, -12)        // Baloo's tall line box
            // Verbatim: as a localized format each piece is isolated, and the sentence ran left to right.
            if pages > 2 {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    number
                    Text(verbatim: "\(Copy.Common.pageNoun(pages)) \(Copy.Onboarding.inADay)").font(Typo.display(19))
                }
            } else {
                // One page and two are words alone («٢ صفحتان» said it twice), in the number's height.
                number.hidden()
                Text(verbatim: "\(Copy.Common.pages(pages)) \(Copy.Onboarding.inADay)").font(Typo.display(28))
            }
        }
        .foregroundStyle(Palette.ink)
        .lineLimit(1).minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.3), value: pages)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Copy.Common.pages(pages)) \(Copy.Onboarding.inADay)")
    }
}

/// Settings' «صفحات كل صلاة».
struct PagesSheet: View {
    @Environment(AppModel.self) private var model
    @State private var height: CGFloat = 560

    var body: some View {
        let split = model.prayerSplit
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: Copy.Settings.pagesPerPrayer).padding(.top, 22)
                DayTotal(pages: split.reduce(0, +), line: model.dayTotalIsFixed ? nil : Copy.Onboarding.khatmahEvery(split.reduce(0, +)))
                PagesPerPrayer(split: split, keepsTotal: model.dayTotalIsFixed) { model.setPrayerPages($0) }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .plainPage()
        .presentationDetents([.height(height)])
        .environment(\.layoutDirection, .rightToLeft)
    }
}
