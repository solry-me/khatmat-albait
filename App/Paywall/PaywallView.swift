import StoreKit
import SwiftUI
import WirdCore

/// «ختمة البيت بلس». Tools only; worship is always free. Never forced: the sheet always closes
/// with its handle, and «لا أستطيع الدفع الآن» gives Plus for free. Shows the price, the period,
/// the trial and what follows it, auto-renewal, how to cancel, restore and the links, as Apple
/// requires (guideline 3.1.2).
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onFinish: (() -> Void)? = nil

    enum Plan { case yearly, monthly }
    @State private var plan: Plan = .yearly
    @State private var purchasing = false
    @State private var showCantAfford = false
    @State private var doorOpen = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var demo: Bool { ScreenshotMode.screen != nil }
    private var yearlyPrice: String { model.store.yearly?.displayPrice ?? (demo ? "٩٩ ر.س" : "") }
    private var monthlyPrice: String { model.store.monthly?.displayPrice ?? (demo ? "٢٩ ر.س" : "") }
    private var selectedAvailable: Bool { demo || (plan == .yearly ? model.store.yearly != nil : model.store.monthly != nil) }
    private var trial: Bool { plan == .yearly && model.store.offersTrial }

    /// The yearly price spread over twelve months, as App Store formats it.
    private var yearlyPerMonth: String? {
        if let y = model.store.yearly { return (y.price / 12).formatted(y.priceFormatStyle) }
        return demo ? "٨٫٢٥ ر.س" : nil
    }

    /// How much the yearly plan saves against twelve months, rounded down (only when it's worth saying).
    private var yearlySaving: Int? {
        if let y = model.store.yearly, let m = model.store.monthly, m.price > 0 {
            let ratio = NSDecimalNumber(decimal: y.price / (m.price * 12)).doubleValue
            let saving = Int(((1 - ratio) * 100).rounded(.down))
            return saving >= 10 ? saving : nil
        }
        return demo ? 71 : nil
    }

    /// Home's house in this sheet's light, its main door opening as the sheet comes up: the trial
    /// opens everything. Plus's mark in its sky, under the sheet's handle; the headline on its ground; what Plus
    /// adds as three columns; the two plans; the button and terms together after the plans.
    var body: some View {
        let night = scheme == .dark
        // At night without the moon sprite: in this short crop it would sit behind Plus's name.
        let moment: SkyMoment = night ? SkyMoment(from: .isha, to: .isha, mix: 0, sun: nil, sunWarmth: 1, moon: 0) : .still(.asr)
        GeometryReader { geo in
            let hero = Self.heroHeight(for: geo.size.height)
            ScrollView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        SkyPainting(moment: moment, size: CGSize(width: geo.size.width, height: hero), doorOpen: doorOpen)
                            .mask(LinearGradient(stops: [.init(color: .black, location: 0.72), .init(color: .clear, location: 1)],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(height: hero)
                            .background(alignment: .top) { GroundFall(painting: .house, moment: moment, from: hero * 0.72, reach: 340) }
                            .accessibilityHidden(true)
                        // A short hero (an SE) is all wall and doors, no sky: the name sat over a door
                        // and «بلس» on the plaster (r27 SE). The headline below already says «بلس».
                        if hero >= 200 {
                            header(dark: moment.dominant.isDark)
                                .padding(.top, 16)
                                .padding(.horizontal, Metrics.gutter)
                        }
                    }
                    content.padding(.top, -30).padding(.horizontal, Metrics.gutter)
                    if typeSize.isAccessibilitySize { purchaseSection }
                }
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            // Apple's soft scroll edge under the controls on iOS 26, as Home's floating action: the
            // custom frosted foot ended in a hard line over the plans (owner, 20 Dec 2026).
            .floatingAction {
                if !typeSize.isAccessibilitySize { dock }
            }
        }
        .paintedPage()
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $showCantAfford) {
            CantAffordSheet { finish() }.paperSheet()
        }
        .onAppear {
            // The door opens a moment after the sheet arrives (at once in screenshots).
            if demo { doorOpen = true } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    withAnimation(.easeInOut(duration: 1.4)) { doorOpen = true }
                }
            }
        }
        .task {
            if ScreenshotMode.screen == "paywall-cantafford" { showCantAfford = true }
            Analytics.track(.paywallShown); await model.store.load()
        }
    }

    /// The house over the headline: 262 pt on a 6.1-inch phone and up. On a short screen (an SE's

    /// sheet is about 630 pt) it gives up height so both plans stay above the pinned button and

    /// terms; at 262 the plans sat behind them (r59).

    /// On an SE the monthly plan sat under the button's fade again (r41 #1), so it gives up more.
    static func heroHeight(for height: CGFloat) -> CGFloat { min(262, max(110, height - 540)) }

    /// Plus's name over the sky, «بلس» in its colour (a label: flat). The sheet closes with its handle.
    private func header(dark: Bool) -> some View {
        HStack(spacing: 10) {
            plusNamed(Copy.Paywall.title).font(Typo.display(18)).foregroundStyle(Palette.ink)
                .shadow(color: (dark ? Color.black : Color.white).opacity(0.35), radius: 6)
            Spacer(minLength: 8)
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }

    private var content: some View {
        VStack(spacing: 0) {
            headline
            // Straight on the wash: ink 2 measured 4.0:1 here, under the 4.5 small text needs.
            Text(Copy.Paywall.subtitle)
                .font(Typo.caption).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.top, 6)

            // What Plus adds: three columns on the page, each on a neutral tile (lilac stays for
            // the word «بلس», so the plan and the button lead). The houses column says what Plus
            // now opens: up to ten houses (made or joined from «بيوتي»), thirty people in each.
            HStack(alignment: .top, spacing: 8) {
                let features: [(String, String)] = (FeatureFlags.lock ? [("lock.fill", Copy.Paywall.featureApps)] : [])
                    + [("person.2.fill", Copy.Paywall.featureHouse), ("calendar", Copy.Paywall.featureRecord)]
                ForEach(Array(features.enumerated()), id: \.offset) { _, f in
                    VStack(spacing: 8) {
                        IconTile(symbol: f.0, size: 40)
                        Text(f.1).font(Typo.ui(13, .bold)).foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 18)

            if !yearlyPrice.isEmpty || !monthlyPrice.isEmpty {
                VStack(spacing: 12) {
                    if !yearlyPrice.isEmpty {
                        planCard(.yearly, title: Copy.Paywall.yearly,
                                 // The saving only: the trial is in the headline, the button and the
                                 // terms already (four times was clutter; r41 #14).
                                 note: yearlySaving.map(Copy.Paywall.saving),
                                 price: yearlyPrice, per: Copy.Paywall.perYearUnit,
                                 equivalent: yearlyPerMonth.map(Copy.Paywall.monthlyEquivalent))
                    }
                    if !monthlyPrice.isEmpty {
                        planCard(.monthly, title: Copy.Paywall.monthly, note: nil,
                                 price: monthlyPrice, per: Copy.Paywall.perMonthUnit, equivalent: nil)
                    }
                }
                // The tags that hung over the yearly plan's top edge are gone, so the gap tightens.
                .padding(.top, 22)
            } else if model.store.isLoading {
                Text(Copy.Paywall.loading).font(Typo.body).foregroundStyle(Palette.inkSoft).padding(.top, 24)
            }
            if !selectedAvailable && !model.store.isLoading {
                Button(Copy.Paywall.retry) { Task { await model.store.load(force: true) } }
                    .buttonStyle(SecondaryButtonStyle()).padding(.top, 10)
            }
        }
    }

    /// «٣ أيام من بلس مجانًا», with «بلس» in Plus's own colour. One attributed string, so the
    /// sentence keeps its right-to-left order (separate Text runs lost it). Only while the chosen
    /// plan carries the trial: with the monthly plan chosen it promised free days that plan has not.
    private var headline: some View {
        var line = AttributedString(trial ? Copy.Paywall.headlineTrial(model.store.trialLength) : Copy.Paywall.headline)
        if trial, let plus = line.range(of: Copy.Paywall.plusShort) {
            line[plus].swiftUI.foregroundColor = Palette.lilacInk
        }
        return Text(line)
            .font(Typo.display(29)).foregroundStyle(Palette.ink)
            .multilineTextAlignment(.center)
    }

    /// Underlined and bold, so they read as links rather than more of the terms above (r41 #6).
    private func footLink(_ title: String) -> some View {
        Text(title).underline()
            .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
            // 44 pt wide as well as tall: «الشروط» alone was about 34 pt on an SE (r32).
            .frame(minWidth: 44, maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: 44)
            .contentShape(Rectangle())
    }

    @ViewBuilder private var links: some View {
        Button { Task { await restore() } } label: { footLink(Copy.Paywall.restore) }
        Link(destination: Config.termsURL) { footLink(Copy.Paywall.terms) }
        Link(destination: Config.privacyURL) { footLink(Copy.Paywall.privacy) }
        Button { showCantAfford = true } label: { footLink(Copy.Paywall.cantAfford) }
    }

    @ViewBuilder private var terms: some View {
        if selectedAvailable {
            Text(trial ? Copy.Paywall.smallPrintTrial(yearlyPrice, duration: model.store.trialLength)
                 : Copy.Paywall.smallPrint(plan == .yearly ? yearlyPrice : monthlyPrice,
                                           period: plan == .yearly ? Copy.Paywall.yearlyPeriod : Copy.Paywall.monthlyPeriod))
                // The terms are what Apple reads first: ink 2 held only 4.6:1 on this thin foot
                // over the Asr wash, and less over a deeper hour.
                .font(Typo.small).foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
    }

    /// Keep the selected charge and cancellation terms with the purchase button in both layouts.
    private var purchaseSection: some View {
        VStack(spacing: 0) {
            Button {
                Task { await buy() }
            } label: {
                // Words only: sparkles meant nothing the words don't say.
                if purchasing { ProgressView().tint(Palette.onAccent) } else {
                    Text(trial ? Copy.Paywall.ctaTrial(model.store.trialLength) : Copy.Paywall.ctaBuy)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(purchasing || !selectedAvailable)

            if typeSize.isAccessibilitySize { terms }

            // The reminder is on unless switched off in Settings; said here only when it can
            // actually arrive. A switch in the plans was squeezed against this foot (r56).
            if trial && model.store.showsTrialReminder && model.settings.trialEnabled && model.remindersAllowed {
                Text(Copy.Paywall.trialReminderNote).font(Typo.small).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }

            // A purchase or restore error stays with the controls.
            if let error = model.store.lastError, !demo {
                Text(error).font(Typo.caption).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }

            if !typeSize.isAccessibilitySize { terms }

            Group {
                if typeSize.isAccessibilitySize {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 8) {
                        links
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
                } else {
                    HStack(spacing: 14) { links }
                        .lineLimit(1).minimumScaleFactor(0.85)
                }
            }
            .buttonStyle(.plain)
            .font(Typo.ui(12, .bold)).foregroundStyle(Palette.ink)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 18)
    }

    /// Only standard sizes pin the controls above scrolling content.
    private var dock: some View {
        purchaseSection
            .background {
                // Before iOS 26 there's no scroll edge effect: a frosted foot that fades in slowly.
                if #unavailable(iOS 26.0) {
                    Rectangle().fill(.ultraThinMaterial)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.45)],
                                             startPoint: .top, endPoint: .bottom))
                        .ignoresSafeArea(edges: .bottom)
                }
            }
    }

    /// A plan is a choice like any other: the shared option face and tick (OptionBackground). Its
    /// facts are plain text, never pills (owner, 18 Dec 2026: no solid saffron badges): the yearly
    /// plan's trial and saving under its name, and what it comes to a month under its price, smaller
    /// than the price actually billed.
    private func planCard(_ p: Plan, title: String, note: String?, price: String, per: String, equivalent: String?) -> some View {
        let selected = plan == p
        return Button { plan = p } label: {
            let stacked = typeSize.isAccessibilitySize
            let description = VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.ui(16, .bold)).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: !stacked, vertical: true)
                if let note {
                    Text(note).font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            let charge = VStack(alignment: stacked ? .leading : .trailing, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(price).font(Typo.display(23)).foregroundStyle(Palette.ink)
                    Text(per).font(Typo.small).foregroundStyle(Palette.ink2)
                }
                if let equivalent {
                    Text(equivalent).font(Typo.small).foregroundStyle(Palette.ink2)
                }
            }
            let check = ListCheck(kind: .chosen).opacity(selected ? 1 : 0)
            Group {
                if stacked {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 12) {
                            description
                            Spacer(minLength: 0)
                            check
                        }
                        charge.fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                } else {
                    HStack(spacing: 12) {
                        description
                        Spacer(minLength: 8)
                        charge.fixedSize()
                        check
                    }
                }
            }
            .frame(minHeight: 40)
            .modifier(OptionBackground(selected: selected))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func buy() async {
        guard !demo else { return }
        guard let product = plan == .yearly ? model.store.yearly : model.store.monthly else {
            model.store.lastError = Copy.Paywall.storeUnavailable
            return
        }
        purchasing = true
        let ok = await model.store.purchase(product)
        purchasing = false
        if ok { finish() }
    }

    /// Restoring with nothing to restore used to do nothing at all; now it says so.
    private func restore() async {
        guard !demo else { return }
        await model.store.restore()
        if model.store.hasPlus { finish() } else if model.store.lastError == nil {
            model.store.lastError = Copy.Paywall.nothingToRestore
        }
    }

    private func finish() {
        if let onFinish { onFinish() } else { dismiss() }
    }
}

struct CantAffordSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var done: () -> Void
    @State private var granted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // The same header as every other sheet: the title (the handle closes it).
            ScreenHeader(title: granted ? Copy.Paywall.cantAffordThanks : Copy.Paywall.cantAffordTitle)
            if !granted {
                Text(Copy.Paywall.cantAffordBody).font(Typo.body).foregroundStyle(Palette.inkSoft)
                    .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(granted ? Copy.Common.done : Copy.Paywall.cantAffordButton) {
                if granted { dismiss(); done() } else {
                    model.settings.cantAffordGranted = true
                    Analytics.track(.cantAffordUsed)
                    withAnimation { granted = true }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .scrollIfTooTall()
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.height(340)])
    }
}
