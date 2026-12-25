import StoreKit
import SwiftUI
import WirdCore

/// «ختمة البيت بلس»: one page, in a sheet and in setup. First what Plus brings, under the painting;
/// then, a press later, how the trial goes, the two plans and the terms. Between the two everything moves up together
/// as one long sheet: the painting out of sight, its ground to the top of the page, the first card over it and the
/// second from behind the button, which stays. It is laid out once, and on a shorter page only its rows give way: a
/// layout that drops a piece made two different pages of it.
///
/// The lock and other tools; worship is always free. Never forced: the sheet always closes with its handle, setup goes on for free,
/// and «لا أستطيع الدفع الآن» gives Plus for free. Shows the price, the period, the trial and what follows it,
/// auto-renewal, how to cancel, restore and the links, as Apple requires (guideline 3.1.2).
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.onboardingNav) private var nav
    /// In setup: its own header over the painting, and a way on that costs nothing in sight.
    let inSetup: Bool
    let onFinish: (() -> Void)?

    enum Plan { case yearly, monthly }
    @State private var plan: Plan = ScreenshotMode.screen?.hasPrefix("paywall-monthly") == true ? .monthly : .yearly
    /// On to the trial and the price.
    @State private var onward: Bool
    @State private var purchasing = false
    @State private var restoring = false
    @State private var finished = false
    /// How far a step too long for the page has been scrolled: the painting goes with it.
    @State private var scrolled = Scrolled()
    @State private var showCantAfford = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// iOS's Differentiate Without Colour: a bare check by the chosen plan's name as well as its fill.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    /// `atPrices`: from a page that has said already what Plus brings.
    init(inSetup: Bool = false, atPrices: Bool = false, onFinish: (() -> Void)? = nil) {
        self.inSetup = inSetup
        self.onFinish = onFinish
        _onward = State(initialValue: atPrices || ["paywall-price", "paywall-monthly", "onboarding-plus-price"].contains {
            ScreenshotMode.screen?.hasPrefix($0) == true
        })
    }

    private var demo: Bool { StoreService.showsDemoPrices }
    private var yearlyPrice: String { model.store.yearly?.displayPrice ?? (demo ? StoreService.demoPrices.yearly : "") }
    private var monthlyPrice: String { model.store.monthly?.displayPrice ?? (demo ? StoreService.demoPrices.monthly : "") }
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
        return demo ? StoreService.demoPrices.perMonth : nil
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
        // Until the App Store has answered there is no price to state and no trial to promise: what Plus brings
        // stands there instead, over the loading line or «إعادة المحاولة».
        let priced = onward && selectedAvailable, dark = model.skyPhase.isDark
        GeometryReader { geo in
            let width = geo.size.width, tall = geo.size.height, short = tall < 700, large = typeSize.isAccessibilitySize
            let tight = tall < 630 && !large
            // On a short phone the painting gives up some of its sky, never its door.
            let sky = PlusScene.height(width) * (short ? 0.12 : 0), top = (inSetup ? 24 : 0) - sky
            let bar: CGFloat = inSetup ? 61 : 64
            let room = max(0, top + PlusScene.height(width) * PlusScene.foot - bar)
            // The painting has gone by when its ground stands at the very top, behind the clock in setup.
            let slide = top + PlusScene.height(width) * PlusScene.melts + 14 + geo.safeAreaInsets.top
            // The two steps hang one under the other, a whole page apart, which is further than the painting goes: they
            // are nearer. Nothing of the one ever lies over the other.
            let along = ScreenshotMode.held ?? (priced ? 1 : 0)
            let gone = top - slide * along
            ZStack(alignment: .top) {
                PlusScene(dark: dark, width: width).modifier(GoesWith(scrolled: scrolled)).offset(y: gone)
                    // Its ground goes on past the foot of a short phone, and must not take the button down with it: on
                    // an SE, and in the window an iPad gives an iPhone app, the links Apple asks for were cut off.
                    .frame(height: tall, alignment: .top)
                ZStack(alignment: .top) {
                    step(prices: false, above: bar + room, tall: tall, short: short, tight: tight)
                        .offset(y: -tall * along)
                        .allowsHitTesting(!priced).accessibilityHidden(priced)
                    step(prices: true, above: bar, tall: tall, short: short, tight: tight)
                        .offset(y: tall * (1 - along))
                        .allowsHitTesting(priced).accessibilityHidden(!priced)
                }
                // They go out of sight softly under the page's header and behind the button, which stays.
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: bar)
                        Color.black
                        // At the largest text the button goes with the page, and this is the page's own end.
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: large ? softEnd : 14)
                        if !large { foot(onward).hidden() }
                    }
                }
                PlusHouse(dark: dark, width: width).modifier(GoesWith(scrolled: scrolled)).offset(y: gone)
                    .frame(height: tall, alignment: .top)
                header.frame(maxWidth: .infinity).frame(height: bar)
                if !large { foot(onward).frame(maxHeight: .infinity, alignment: .bottom) }
            }
            .frame(width: width, height: tall, alignment: .top)
            // The prices can also come by themselves, once the App Store has answered.
            .animation(reduceMotion ? nil : Self.glide, value: priced)
        }
        .background { PlainPage(dark: dark) }
        .panes(over: .lane, at: .still(dark ? .isha : .asr))
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.layoutDirection, .rightToLeft)
        .goesBack { if onward { turn(false) } else if inSetup { nav.back?() } else { dismiss() } }
        // Pulled down instead of closed with «تمّ», it left the prices standing for whoever has Plus already.
        .sheet(isPresented: $showCantAfford, onDismiss: { if model.settings.cantAffordGranted { finish() } }) {
            CantAffordSheet { finish() }.plusSheet()
        }
        .settlesFirst(onward)       // the links come where the first step's way on was
        .onChange(of: priced) { _, now in paint(for: now) }
        // Also when the prices come by themselves: the step VoiceOver stood on is hidden from it then.
        .onChange(of: [onward, priced]) { _, _ in VoiceOver.screenChanged() }
        .onChange(of: Smoothness.Hand.shared.prices) { _, open in turn(open) }
        // Plus can come while the page waits: a parent approves, or it was bought on another phone.
        .onChange(of: model.store.hasPlus) { _, has in if has { finish() } }
        // Said where it is shown: under the button.
        .speaks(onward && !demo ? model.store.lastError : nil)
        .task {
            // In setup it takes the last step's place, without a word.
            if inSetup { VoiceOver.screenChanged() }
            if ScreenshotMode.screen == "paywall-cantafford" { showCantAfford = true }
            Analytics.track(.paywallShown); await model.store.load()
        }
        // One plan alone on sale here: it is the one chosen, whenever the App Store gets round to saying so.
        .onChange(of: model.store.yearly == nil && model.store.monthly != nil, initial: true) { _, alone in
            if alone { plan = .monthly }
        }
    }

    /// One step: its words and its card, and the room the button takes under them. What doesn't fit scrolls.
    private func step(prices: Bool, above: CGFloat, tall: CGFloat, short: Bool, tight: Bool) -> AnyView {
        let large = typeSize.isAccessibilitySize
        return AnyView(ScrollView {
            VStack(spacing: 0) {
                Color.clear.frame(height: above)
                title(prices: prices, short: short)
                Spacer(minLength: tight ? 6 : 10).frame(maxHeight: 26)
                // The rows take what room there is, before the gap under them.
                Group {
                    if prices {
                        VStack(spacing: tight ? 10 : Metrics.cardGap) {
                            PlusSteps(steps: steps, short: short, tight: tight)
                            plans
                        }
                    } else {
                        PlusBenefits(short: short, tight: tight, plays: !onward || !selectedAvailable)
                    }
                }
                .padding(.horizontal, Metrics.gutter)
                .layoutPriority(1)
                if !prices, onward, !selectedAvailable { waiting.padding(.horizontal, Metrics.gutter).padding(.top, 14) }
                Spacer(minLength: 14)
                // At the largest text it is too tall to stand still: there it goes with the page.
                if large { foot(prices || onward).padding(.bottom, softEnd) } else { foot(prices || onward && !selectedAvailable).hidden() }
            }
            .frame(minHeight: tall)
            .pullsNoFurther()
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            scrolled.steps[prices] = y
            if prices == (onward && selectedAvailable) { scrolled.y = y }
        })
    }

    private static let glide = Animation.smooth(duration: 0.65)
    /// Where the page fades out at the largest text, and the room its last line needs over that.
    private let softEnd: CGFloat = 36

    /// To the prices, and back.
    private func turn(_ on: Bool) {
        withAnimation(reduceMotion ? nil : Self.glide) { onward = on }
    }

    /// The painting goes, with the slide, to where the step that comes has been scrolled: each keeps its place while the
    /// other is there. (Put back at the press, it jumped down behind the words, and stayed there on the way back.)
    private func paint(for prices: Bool) {
        withAnimation(reduceMotion ? nil : Self.glide) { scrolled.y = scrolled.steps[prices] ?? 0 }
    }

    @ViewBuilder private var header: some View {
        if inSetup {
            OnboardingHeader(counts: false)
                .environment(\.onboardingNav, OnboardingNav(index: nav.index, total: nav.total, back: onward ? { turn(false) } : nav.back))
                .padding(.horizontal, Metrics.gutter)
        } else {
            HStack {
                if onward { BackTile { turn(false) }.transition(.inTurn) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 18)
        }
    }

    private func title(prices: Bool, short: Bool) -> some View {
        let large = typeSize.isAccessibilitySize
        let words = !prices ? (FeatureFlags.lock ? Copy.Paywall.headlineLock : Copy.Paywall.headline) : trial ? Copy.Paywall.nothingToday : Copy.Paywall.allFromToday
        return VStack(spacing: 0) {
            // On the sand by day the lilac of «بلس» held only 3.8:1; this holds seven.
            plusNamed(Copy.Paywall.title, plus: model.skyPhase.isDark ? Palette.lilacInk : Color(hex: 0x3A2768))
                .font(Typo.ui(15, .bold)).foregroundStyle(Palette.ink)
            // Smaller over the prices: App Review can refuse a page where the free week is louder than what
            // will be charged after it. With the plan pressed it changes at once, as the rows, the terms and the
            // button do: taking its turn, it spoke of the one plan for a moment while they spoke of the other.
            Text(words).font(Typo.display(prices ? 28 : short ? 36 : 46))
                .foregroundStyle(Palette.ink)
                .lineLimit(large ? nil : 1).minimumScaleFactor(large ? 1 : 0.6)
                .multilineTextAlignment(.center)
                .contentTransition(.identity)
                .accessibilityAddTraits(.isHeader)
                .modifier(ClosesSheet())
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Metrics.gutter)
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
        }
    }

    /// In the prices' place until there are some.
    @ViewBuilder private var waiting: some View {
        if model.store.isLoading {
            Text(Copy.Paywall.loading).font(Typo.body).foregroundStyle(Palette.inkSoft)
        } else {
            Button(Copy.Common.retry) { Task { await model.store.load(force: true) } }
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    /// Underlined and bold, so they read as links rather than more of the terms above. `wide`: one of two columns, on
    /// as many lines as it needs.
    private func footLink(_ title: String, wide: Bool) -> some View {
        Text(title).underline()
            .fixedSize(horizontal: false, vertical: wide)
            // 44 pt wide as well as tall: «الشروط» alone was about 34 pt on an SE.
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

    /// The button, the same one in both steps; under the prices what it costs, word for word, and the links; in setup the
    /// way on that costs nothing.
    private func foot(_ onward: Bool) -> AnyView {
        let words = !onward ? (trialOffered ? Copy.Paywall.freeFor(model.store.trialLength) : Copy.Paywall.seeOptions)
            : trial ? Copy.Paywall.ctaTrial : Copy.Paywall.ctaBuy
        return AnyView(VStack(spacing: 0) {
            Button {
                if onward { Task { await buy() } } else { turn(true) }
            } label: {
                // Words only: sparkles meant nothing the words don't say. They take turns from step to step, and change
                // at once with the plan.
                ZStack {
                    if purchasing { ProgressView().tint(Palette.onAccent) } else { Text(words).contentTransition(.identity).id(onward).transition(.inTurn) }
                }
            }
            .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
            .accessibilityLabel(words)       // while the spinner stands for it, too
            .disabled(onward && (purchasing || !selectedAvailable))
            if onward {
                VStack(spacing: 0) {
                    // A purchase or restore error stays with the controls.
                    if let error = model.store.lastError, !demo {
                        Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 8)
                    }
                    terms
                    links
                }
                .transition(.inTurn)
            }
            if inSetup {
                Button(Copy.Onboarding.continueFree) { finish() }
                    .buttonStyle(QuietButtonStyle())
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, onward || inSetup ? 4 : 16))
    }

    private var links: some View {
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

    /// The two plans side by side, the price largest. A plan is a choice like any other: the chosen one fills, in
    /// Plus's colour. The saving is plain text, never a pill.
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
            .padding(.horizontal, Metrics.cardInset).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .plusCard(radius: Metrics.cardRadius, chosen: selected)
            .animation(.easeOut(duration: 0.15), value: selected)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func buy() async {
        // The test copy on the owner's phone has no store behind it: it ends as a purchase does, with Plus (`TestDesk`
        // takes it away again).
        guard !demo else {
            if StoreService.isTestCopy { model.settings.cantAffordGranted = true; finish() }
            return
        }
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
                ScreenHeader(title: granted ? Copy.Paywall.cantAffordThanks : Copy.Paywall.cantAffordTitle).onSheet(over: 16)
                // The words before keep their room, so the sheet keeps its height once Plus is on.
                ZStack(alignment: .topLeading) {
                    Text(Copy.Paywall.cantAffordBody).opacity(granted ? 0 : 1).accessibilityHidden(granted)
                        .animation(.easeIn(duration: 0.12), value: granted)
                    if granted && charging { Text(Copy.Paywall.stillCharging).transition(.inTurn) }
                }
                .font(Typo.body).foregroundStyle(Palette.inkSoft)
                .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                let words = granted ? Copy.Common.done : Copy.Paywall.cantAffordButton
                Button {
                    if granted { dismiss(); done() } else {
                        model.settings.cantAffordGranted = true
                        Analytics.track(.cantAffordUsed)
                        withAnimation { granted = true }
                    }
                } label: {
                    Text(words).takesTurns(words)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityLabel(words)
                .padding(.top, 8)
            }
            .sheetMargins()
            .settlesFirst(granted)
        }
        .speaks(granted ? Copy.Paywall.cantAffordThanks : nil)
        .task { charging = await model.store.isStillTryingToCharge() }
    }
}

@MainActor
@Observable
private final class Scrolled {
    var y: CGFloat = 0
    /// Each step's own, the prices' under true.
    @ObservationIgnored var steps: [Bool: CGFloat] = [:]
}

/// Read here and nowhere else, so that a scroll moves the painting and makes nothing again.
private struct GoesWith: ViewModifier {
    let scrolled: Scrolled
    func body(content: Content) -> some View { content.offset(y: -scrolled.y) }
}
