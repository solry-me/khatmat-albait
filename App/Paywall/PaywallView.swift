import StoreKit
import SwiftUI
import WirdCore

/// «ختمة البيت بلس» on two pages (`PlusPage`): what Plus brings, then how the trial goes, the two plans and the
/// button with its terms. Setup shows the first itself and opens this at the second. Tools only; worship is
/// always free. Never forced: the sheet always closes with its handle, and «لا أستطيع الدفع الآن» gives Plus
/// for free. Shows the price, the period, the trial and what follows it, auto-renewal, how to cancel, restore
/// and the links, as Apple requires (guideline 3.1.2).
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onFinish: (() -> Void)? = nil
    /// Setup has already shown what Plus brings.
    var fromSetup = false

    enum Plan { case yearly, monthly }
    @State private var plan: Plan = ScreenshotMode.screen?.hasPrefix("paywall-monthly") == true ? .monthly : .yearly
    /// On to the trial and the price.
    @State private var onward = ["paywall-price", "paywall-monthly"].contains { ScreenshotMode.screen?.hasPrefix($0) == true }
    @State private var purchasing = false
    @State private var restoring = false
    @State private var finished = false
    @State private var showCantAfford = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// iOS's Differentiate Without Colour: a bare check by the chosen plan's name as well as its fill.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    private var demo: Bool { StoreService.showsDemoPrices }
    private var yearlyPrice: String { model.store.yearly?.displayPrice ?? (demo ? "٩٩ ر.س" : "") }
    private var monthlyPrice: String { model.store.monthly?.displayPrice ?? (demo ? "٢٩ ر.س" : "") }
    private var selectedAvailable: Bool { demo || (plan == .yearly ? model.store.yearly != nil : model.store.monthly != nil) }
    private var trialOffered: Bool { model.store.offersTrial }
    private var trial: Bool { plan == .yearly && trialOffered }

    /// What happens and when, for the plan chosen.
    private var steps: [PlusSteps.Step] {
        let days = model.store.trialDays
        guard trial else {
            return [.init(symbol: "lock.open.fill", when: Copy.Paywall.today, what: Copy.Paywall.opensAndCharges(plan == .yearly ? yearlyPrice : monthlyPrice)),
                    .init(symbol: "arrow.clockwise", when: plan == .yearly ? Copy.Paywall.everyYear : Copy.Paywall.everyMonth, what: Copy.Paywall.renews),
                    .init(symbol: "xmark", when: Copy.Paywall.anyTime, what: Copy.Paywall.cancels)]
        }
        // The reminder is promised only when it can arrive; otherwise the last day to cancel is said instead
        // (Apple's line is 24 hours before the end).
        let reminded = model.store.showsTrialReminder && model.settings.trialEnabled && model.remindersAllowed
        return [.init(symbol: "lock.open.fill", when: Copy.Paywall.today, what: Copy.Paywall.opens),
                reminded ? .init(symbol: "bell.fill", when: Copy.Paywall.after(days - 2), what: Copy.Paywall.reminds)
                         : .init(symbol: "calendar", when: Copy.Paywall.after(max(1, days - 1)), what: Copy.Paywall.lastToCancel),
                .init(symbol: "star.fill", when: Copy.Paywall.after(days), what: Copy.Paywall.begins)]
    }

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

    var body: some View {
        let price = fromSetup || onward
        // Until the App Store has answered there is no price to state and no trial to promise: what Plus brings
        // stands there instead, over the loading line or «إعادة المحاولة».
        let priced = price && selectedAvailable
        PlusPage(headline: !priced ? Copy.Paywall.headline : trial ? Copy.Paywall.nothingToday : Copy.Paywall.allFromToday,
                 // Smaller than the prices: App Review can refuse a page where the free week is louder than what
                 // will be charged after it.
                 headlineSize: price ? 28 : 46) {
            HStack {
                if onward && !fromSetup { BackTile { withAnimation(.smooth(duration: 0.4)) { onward = false } } }
                Spacer(minLength: 0)
            }
            .frame(height: 46)
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
        } card: { row in
            if priced { PlusSteps(steps: steps, row: row) } else { PlusBenefits(row: row) }
        } foot: {
            if price { purchaseSection } else {
                Button(trialOffered ? Copy.Paywall.freeFor(model.store.trialLength) : Copy.Paywall.seeOptions) {
                    withAnimation(.smooth(duration: 0.4)) { onward = true }
                }
                .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 16)
            }
        }
        // Pulled down instead of closed with «تمّ», it left the prices standing for whoever has Plus already.
        .sheet(isPresented: $showCantAfford, onDismiss: { if model.settings.cantAffordGranted { finish() } }) {
            CantAffordSheet { finish() }.plusSheet()
        }
        .settlesFirst(onward)       // the links stand where the first page's button was
        .onChange(of: onward) { _, _ in VoiceOver.screenChanged() }
        // Plus can come while the page waits: a parent approves, or it was bought on another phone.
        .onChange(of: model.store.hasPlus) { _, has in if has { finish() } }
        // Said where it is shown: under the button.
        .speaks(price && !demo ? model.store.lastError : nil)
        .task {
            if ScreenshotMode.screen == "paywall-cantafford" { showCantAfford = true }
            Analytics.track(.paywallShown); await model.store.load()
        }
        // One plan alone on sale here: it is the one chosen, whenever the App Store gets round to saying so.
        .onChange(of: model.store.yearly == nil && model.store.monthly != nil, initial: true) { _, alone in
            if alone { plan = .monthly }
        }
    }

    @ViewBuilder private var plans: some View {
        if !yearlyPrice.isEmpty || !monthlyPrice.isEmpty {
            let side = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            side {
                if !yearlyPrice.isEmpty {
                    planCard(.yearly, title: Copy.Paywall.yearly, note: yearlySaving.map(Copy.Paywall.saving),
                             price: yearlyPrice, equivalent: yearlyPerMonth.map(Copy.Paywall.monthlyEquivalent))
                }
                if !monthlyPrice.isEmpty {
                    planCard(.monthly, title: Copy.Paywall.monthly, note: nil, price: monthlyPrice, equivalent: Copy.Paywall.everyMonth)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else if model.store.isLoading {
            Text(Copy.Paywall.loading).font(Typo.body).foregroundStyle(Palette.inkSoft)
        }
        if !selectedAvailable && !model.store.isLoading {
            Button(Copy.Common.retry) { Task { await model.store.load(force: true) } }
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    /// Underlined and bold, so they read as links rather than more of the terms above (r41 #6). `wide`: one of
    /// two columns, on as many lines as it needs.
    private func footLink(_ title: String, wide: Bool) -> some View {
        Text(title).underline()
            .fixedSize(horizontal: false, vertical: wide)
            // 44 pt wide as well as tall: «الشروط» alone was about 34 pt on an SE (r32).
            .frame(minWidth: 44, maxWidth: wide ? .infinity : nil, minHeight: 44)
            .contentShape(Rectangle())
    }

    @ViewBuilder private func firstLinks(wide: Bool) -> some View {
        Button { Task { await restore() } } label: { footLink(Copy.Paywall.restore, wide: wide) }
            .disabled(restoring)
        Link(destination: Config.termsURL) { footLink(Copy.Paywall.terms, wide: wide) }
    }

    @ViewBuilder private func lastLinks(wide: Bool) -> some View {
        Link(destination: Config.privacyURL) { footLink(Copy.Paywall.privacy, wide: wide) }
        Button { showCantAfford = true } label: { footLink(Copy.Paywall.cantAfford, wide: wide) }
    }

    private var linksInRow: some View {
        HStack(spacing: 14) { firstLinks(wide: false); lastLinks(wide: false) }
            .lineLimit(1).minimumScaleFactor(0.85)
    }

    private var linksInColumns: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) { firstLinks(wide: true) }
            HStack(spacing: 12) { lastLinks(wide: true) }
        }
        .multilineTextAlignment(.center)
        .padding(.top, 12)
    }

    private func smallPrint(of p: Plan) -> String {
        p == .monthly ? Copy.Paywall.smallPrint(monthlyPrice, period: Copy.Paywall.monthlyPeriod)
            : trialOffered ? Copy.Paywall.smallPrintTrial(yearlyPrice, duration: model.store.trialLength)
            : Copy.Paywall.smallPrint(yearlyPrice, period: Copy.Paywall.yearlyPeriod)
    }

    @ViewBuilder private var terms: some View {
        if selectedAvailable {
            // As tall as the longer of the two, whichever is chosen: a line more or less moved the plans under the finger.
            ZStack(alignment: .top) {
                if !yearlyPrice.isEmpty { Text(smallPrint(of: .yearly)).opacity(plan == .yearly ? 1 : 0).accessibilityHidden(plan != .yearly) }
                if !monthlyPrice.isEmpty { Text(smallPrint(of: .monthly)).opacity(plan == .monthly ? 1 : 0).accessibilityHidden(plan != .monthly) }
            }
            // The terms are what Apple reads first: ink 2 held only 4.6:1 on this thin foot
            // over the Asr wash, and less over a deeper hour.
            .font(Typo.small).foregroundStyle(Palette.inkSoft)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
        }
    }

    /// The plans, the button and what it costs stay together and in sight: scrolled with the page, the
    /// prices lay behind the button.
    private var purchaseSection: some View {
        let words = trial ? Copy.Paywall.ctaTrial : Copy.Paywall.ctaBuy
        return VStack(spacing: 0) {
            VStack(spacing: 10) { plans }.padding(.bottom, 12)
            Button {
                Task { await buy() }
            } label: {
                // Words only: sparkles meant nothing the words don't say.
                if purchasing { ProgressView().tint(Palette.onAccent) } else { Text(words) }
            }
            .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
            .accessibilityLabel(words)       // while the spinner stands for it, too
            .disabled(purchasing || !selectedAvailable)

            if typeSize.isAccessibilitySize { terms }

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
                    linksInColumns
                } else if typeSize > .large {
                    // Larger text, before the accessibility sizes: «لا أستطيع الدفع الآن» ended in «…» on an SE.
                    ViewThatFits(in: .horizontal) {
                        linksInRow
                        linksInColumns
                    }
                } else {
                    linksInRow
                }
            }
            .buttonStyle(.plain)
            .font(Typo.ui(12, .bold)).foregroundStyle(Palette.ink)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    /// The two plans side by side, the price largest. A plan is a choice like any other: the chosen one
    /// fills, in Plus's colour. The saving is plain text, never a pill (owner, 18 Dec 2026).
    private func planCard(_ p: Plan, title: String, note: String?, price: String, equivalent: String?) -> some View {
        let selected = plan == p, large = typeSize.isAccessibilitySize
        // Ink: on the chosen plan's own lilac the saving, in lilac, was 2 to 3:1 at night.
        let small = Palette.ink
        let name = HStack(spacing: 4) {
            if selected && withoutColour { ListCheck(kind: .chosen, size: 13) }
            Text(title).font(Typo.ui(15, .bold)).foregroundStyle(Palette.ink)
        }
        return Button { plan = p } label: {
            VStack(alignment: .leading, spacing: 2) {
                if large {
                    name
                    if let note { Text(note).font(Typo.captionBold).foregroundStyle(small) }
                } else {
                    HStack(spacing: 6) {
                        name
                        Spacer(minLength: 4)
                        if let note { Text(note).font(Typo.captionBold).foregroundStyle(small) }
                    }
                }
                Text(price).font(Typo.display(34)).foregroundStyle(Palette.ink)
                if let equivalent { Text(equivalent).font(Typo.caption).foregroundStyle(small) }
                Spacer(minLength: 0)
            }
            .lineLimit(large ? nil : 1).minimumScaleFactor(large ? 1 : 0.65)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .plusCard(radius: 24, chosen: selected)
            .animation(.easeOut(duration: 0.15), value: selected)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func buy() async {
        // The test copy on the owner's phone has no store behind it: it ends as a purchase does.
        guard !demo else { if StoreService.isTestCopy { finish() }; return }
        guard let product = plan == .yearly ? model.store.yearly : model.store.monthly else {
            model.store.lastError = Copy.Paywall.storeUnavailable
            return
        }
        purchasing = true
        let ok = await model.store.purchase(product)
        purchasing = false
        if ok { finish() }
    }

    private func restore() async {
        guard !demo, !restoring else { return }
        restoring = true
        let ok = await model.store.restore()
        restoring = false
        if ok { finish() }
    }

    /// Once: what is bought here ends the page twice over, by the button and by Plus coming on.
    private func finish() {
        guard !finished else { return }
        finished = true
        if let onFinish { onFinish() } else { dismiss() }
    }
}

struct CantAffordSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var done: () -> Void
    @State private var granted = false
    /// «بلا دفع» isn't the whole truth for them: the payment that failed can still be taken.
    @State private var charging = false

    var body: some View {
        FittedSheet(about: 310) {
            VStack(alignment: .leading, spacing: 16) {
                // The same header as every other sheet: the title (the handle closes it).
                ScreenHeader(title: granted ? Copy.Paywall.cantAffordThanks : Copy.Paywall.cantAffordTitle)
                // The words before keep their room, so the sheet keeps its height once Plus is on.
                ZStack(alignment: .topLeading) {
                    Text(Copy.Paywall.cantAffordBody).opacity(granted ? 0 : 1).accessibilityHidden(granted)
                    if granted && charging { Text(Copy.Paywall.stillCharging) }
                }
                .font(Typo.body).foregroundStyle(Palette.inkSoft)
                .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                Button(granted ? Copy.Common.done : Copy.Paywall.cantAffordButton) {
                    if granted { dismiss(); done() } else {
                        model.settings.cantAffordGranted = true
                        Analytics.track(.cantAffordUsed)
                        withAnimation { granted = true }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
            }
            .padding(24)
            .settlesFirst(granted)
        }
        .speaks(granted ? Copy.Paywall.cantAffordThanks : nil)
        .task { charging = await model.store.isStillTryingToCharge() }
    }
}
