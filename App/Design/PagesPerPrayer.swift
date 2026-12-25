import SwiftUI
import WirdCore

/// How many pages after each prayer, none included: setup's plan and settings use the same one. Each prayer is Home's
/// house at its hour, and the sky over it grows with its pages; the one pressed is the one the − and + under them change.
/// (Five rows of buttons and numbers were too much to look at for one question.) A daily goal is the sum of its prayers,
/// so its total moves; a khatmah's day is set by its finish, so a page moves from one prayer to another.
struct PagesPerPrayer: View {
    /// The day's pages in `PrayerSlot.obligatory` order.
    let split: [Int]
    let keepsTotal: Bool
    /// What those pages come to, said once, under them.
    var leadsTo: String?
    let change: ([Int]) -> Void
    @Environment(\.shortStep) private var short
    @Environment(\.stepRoom) private var room
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    @State private var chosen = 0

    /// The house alone, and the sky that the pages add to it.
    private var house: CGFloat { short ? 58 : 78 }
    /// In setup it takes what a taller phone has over: at one height, the page stood empty over the columns.
    private var sky: CGFloat { short ? 84 : 140 + (typeSize > .xLarge ? 0 : min(max(room - 590, 0), 70)) }

    var body: some View {
        VStack(spacing: short ? 14 : 24) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in column(i, slot) }
            }
            .frame(height: house + sky + 66, alignment: .bottom)
            // Five in the width of a phone: larger, the names broke. The one pressed is named again under them.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            stepper
            total
        }
        .sensoryFeedback(.selection, trigger: split)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: split)
        .animation(.easeOut(duration: 0.15), value: chosen)
    }

    private func column(_ i: Int, _ slot: PrayerSlot) -> some View {
        let pages = split[i], on = i == chosen, name = Copy.Prayer.name(slot)
        // Six pages reach the top; whoever reads more has all five drawn smaller, never cut.
        let tall = house + sky * CGFloat(pages) / CGFloat(max(6, split.max() ?? 0))
        return Button { chosen = i } label: {
            VStack(spacing: 0) {
                Text(pages > 0 ? pages.ar : "–").font(Typo.display(on ? 30 : 22)).foregroundStyle(on ? Palette.ink : Palette.ink2)
                    .contentTransition(.numericText())
                    .frame(height: 38, alignment: .bottom)
                    .padding(.bottom, -2)
                PrayerColumn(slot: slot).frame(height: tall)
                    // At night Isha's black sky was the page's own, and its column had no top.
                    .overlay { Color.white.opacity(slot == .isha && scheme == .dark ? 0.09 : 0) }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .saturation(pages > 0 ? 1 : 0.12)
                    // The others step back, so the one that + and − change is seen at once.
                    .opacity(on ? 1 : 0.38)
                Text(name).font(Typo.ui(14.5, on ? .bold : .medium)).foregroundStyle(on ? Palette.ink : Palette.ink2)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(height: 30, alignment: .bottom)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.afterPrayer(name))
        .accessibilityValue(pages > 0 ? Copy.Common.pages(pages) : Copy.Onboarding.noPages)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAdjustableAction { direction in
            chosen = i
            change(WirdPlanner.split(split, changing: i, by: direction == .increment ? 1 : -1, keepsTotal: keepsTotal))
        }
    }

    private var stepper: some View {
        HStack(spacing: 12) {
            step("minus", Copy.Onboarding.pageLess, by: -1)
            Text(Copy.Home.afterPrayer(Copy.Prayer.name(PrayerSlot.obligatory[chosen])))
                .font(Typo.display(21)).foregroundStyle(Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.identity)
                .frame(width: 148)
                .accessibilityHidden(true)
            step("plus", Copy.Onboarding.pageMore, by: 1)
        }
        .frame(maxWidth: .infinity)
    }

    private func step(_ symbol: String, _ label: String, by delta: Int) -> some View {
        let next = WirdPlanner.split(split, changing: chosen, by: delta, keepsTotal: keepsTotal)
        return Button { change(next) } label: {
            Image(systemName: symbol).font(.system(size: 20, weight: .bold))
                .foregroundStyle(Palette.ink)
                .frame(width: 54, height: 54)
                .background(Palette.control, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(TileButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .disabled(next == split)
        .opacity(next == split ? 0.4 : 1)
        .accessibilityLabel(label)
    }

    /// «٢٤ صفحة في اليوم، ختمة كل ٢٦ يومًا». Verbatim: as a localized format each piece is isolated, and the sentence ran
    /// left to right.
    private var total: some View {
        let day = "\(Copy.Common.pages(split.reduce(0, +))) \(Copy.Onboarding.inADay)"
        return Text(verbatim: leadsTo.map { "\(day)، \($0)" } ?? day)
            .font(Typo.ui(16, .medium)).foregroundStyle(Palette.inkSoft)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .contentTransition(.identity)
    }
}

/// A prayer's own hour in a column: the house and its lane at the foot, as in Home's tiles, and its sky as far up as the
/// column goes.
private struct PrayerColumn: View {
    let slot: PrayerSlot
    /// The part of the painting shown, from here to its right edge: the whole door, and the sun whole or not at all.
    private static let left = 0.36

    var body: some View {
        GeometryReader { g in
            let side = g.size.width / (1 - Self.left), moment = SkyMoment.still(SkyFrame(rawValue: slot.rawValue) ?? .dhuhr)
            SkyPainting(moment: moment, size: CGSize(width: side, height: side), fixed: true)
                .overlay(alignment: .top) { SkyAbove(moment: moment, melt: 18) }
                .compositingGroup()
                .offset(x: g.size.width - side, y: g.size.height - side)
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
    }
}

/// Settings' «صفحات كل صلاة».
struct PagesSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let split = model.prayerSplit
        FittedSheet(about: 560) {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: Copy.Settings.pagesPerPrayer).onSheet(over: 18)
                PagesPerPrayer(split: split, keepsTotal: model.dayTotalIsFixed,
                               leadsTo: model.dayTotalIsFixed ? nil : Copy.Onboarding.khatmahEvery(split.reduce(0, +))) { model.setPrayerPages($0) }
            }
            .sheetMargins()
        }
    }
}
