import StoreKit
import SwiftUI

/// «ختمة البيت بلس». Tools only; worship is always free. Never forced: there's always «لاحقًا»
/// and «لا تستطيع الدفع؟». Shows price, period, auto-renew and links as Apple requires.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onFinish: (() -> Void)? = nil

    enum Plan { case yearly, monthly }
    @State private var plan: Plan = .yearly
    @State private var purchasing = false
    @State private var showCantAfford = false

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

    /// After Sukoon's: everything on one screen, in one order. The Plus mark and ✕; one headline;
    /// one line on what stays free; the trial's three steps; one card of what Plus adds; the two
    /// plans; the button; one line of terms; the links. No painting, nothing said twice.
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    IconTile(symbol: "plus", color: Palette.lilac, size: 38)
                    Text(Copy.Paywall.title).font(Typo.display(19)).foregroundStyle(Palette.ink)
                    Spacer(minLength: 8)
                    CloseTile { finish() }
                }
                .padding(.top, 14)

                Text(model.store.offersTrial ? Copy.Paywall.headlineTrial(model.store.trialLength) : Copy.Paywall.headline)
                    .font(Typo.display(30)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 16)
                Text(Copy.Paywall.subtitle)
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)

                if model.store.offersTrial {
                    TrialTimeline(duration: model.store.trialLength, showReminder: model.store.showsTrialReminder)
                        .padding(.top, 20)
                }

                VStack(spacing: 0) {
                    let features: [(String, String)] = (FeatureFlags.lock ? [("lock.fill", Copy.Paywall.benefitApps)] : [])
                        + [("person.2.fill", Copy.Paywall.benefitCircles), ("calendar", Copy.Paywall.benefitStats)]
                    ForEach(Array(features.enumerated()), id: \.offset) { i, f in
                        if i > 0 { DashedDivider() }
                        HStack(spacing: 12) {
                            IconTile(symbol: f.0, size: 32)
                            Text(f.1).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 4)
                .panel(padding: 0)
                .padding(.top, 20)

                if !yearlyPrice.isEmpty || !monthlyPrice.isEmpty {
                    VStack(spacing: 10) {
                        if !yearlyPrice.isEmpty {
                            planCard(.yearly, title: Copy.Paywall.yearly,
                                     badge: model.store.offersTrial ? Copy.Paywall.trialBadge(model.store.trialLength) : nil,
                                     detail: yearlyPerMonth.map(Copy.Paywall.perMonth),
                                     price: yearlyPrice, per: Copy.Paywall.perYearUnit)
                        }
                        if !monthlyPrice.isEmpty {
                            planCard(.monthly, title: Copy.Paywall.monthly, badge: nil, detail: nil,
                                     price: monthlyPrice, per: Copy.Paywall.perMonthUnit)
                        }
                    }
                    .padding(.top, 20)
                } else if model.store.isLoading {
                    Text(Copy.Paywall.loading).font(Typo.body).foregroundStyle(Palette.ink2).padding(.top, 20)
                }
                if let error = model.store.lastError, !demo {
                    Text(error).font(Typo.caption).foregroundStyle(Palette.ink2).padding(.top, 10)
                }
                if !selectedAvailable && !model.store.isLoading {
                    Button(Copy.Paywall.retry) { Task { await model.store.load(force: true) } }
                        .buttonStyle(SecondaryButtonStyle()).padding(.top, 10)
                }

                Button {
                    Task { await buy() }
                } label: {
                    if purchasing { ProgressView().tint(Palette.onAccent) } else {
                        Text(trial ? Copy.Paywall.ctaTrial(model.store.trialLength) : Copy.Paywall.ctaBuy)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(purchasing || !selectedAvailable)
                .padding(.top, 20)

                if selectedAvailable {
                    Text(trial ? Copy.Paywall.smallPrintTrial(yearlyPrice, duration: model.store.trialLength)
                         : Copy.Paywall.smallPrint(plan == .yearly ? yearlyPrice : monthlyPrice,
                                                   period: plan == .yearly ? Copy.Paywall.yearlyPeriod : Copy.Paywall.monthlyPeriod))
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                }

                HStack(spacing: 16) {
                    Button(Copy.Paywall.restore) { Task { await model.store.restore(); if model.store.hasPlus { finish() } } }
                    Link(Copy.Paywall.terms, destination: Config.termsURL)
                    Link(Copy.Paywall.privacy, destination: Config.privacyURL)
                }
                .font(Typo.ui(12, .medium)).foregroundStyle(Palette.ink2)
                .frame(minHeight: 36)
                .padding(.top, 6)
                Button(Copy.Paywall.cantAfford) { showCantAfford = true }
                    .font(Typo.ui(12, .medium)).foregroundStyle(Palette.ink2)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $showCantAfford) {
            CantAffordSheet { finish() }.paperSheet()
        }
        .task {
            if ScreenshotMode.screen == "paywall-cantafford" { showCantAfford = true }
            Analytics.track(.paywallShown); await model.store.load()
        }
    }

    /// A plan is a choice like any other: the shared option face and tick (OptionBackground).
    private func planCard(_ p: Plan, title: String, badge: String?, detail: String?, price: String, per: String) -> some View {
        let selected = plan == p
        return Button { plan = p } label: {
            HStack(spacing: 12) {
                CheckDot(kind: .chosen, on: selected)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(title).font(Typo.ui(16, .bold)).foregroundStyle(Palette.ink).fixedSize()
                        if let badge { Badge(text: badge, tone: .plain) }
                    }
                    if let detail { Text(detail).font(Typo.caption).foregroundStyle(Palette.ink2).fixedSize() }
                }
                .layoutPriority(1)
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(price).font(Typo.display(21)).foregroundStyle(Palette.ink)
                    Text(per).font(Typo.small).foregroundStyle(Palette.ink2)
                }
            }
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
            // The same header as every other sheet: title, and the sky ✕ at the far end.
            ScreenHeader(title: granted ? Copy.Paywall.cantAffordThanks : Copy.Paywall.cantAffordTitle,
                         tile: .close({ dismiss() }))
            if !granted {
                Text(Copy.Paywall.cantAffordBody).font(Typo.body).foregroundStyle(Palette.ink2)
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
        .background(Palette.sheet.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.height(340)])
    }
}
