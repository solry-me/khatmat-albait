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

    var body: some View {
        ZStack {
            Palette.night.ignoresSafeArea()
            VStack(spacing: 0) {
                // Home's house at night: the same picture as Home after Isha, not a new motif.
                Image("scene-house-isha").resizable().scaledToFill()
                    .frame(height: 300).frame(maxWidth: .infinity).clipped()
                    .overlay(LinearGradient(colors: [.clear, Palette.night], startPoint: .center, endPoint: .bottom))
                Spacer()
            }
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    // The sheet's ✕ at the far end, as on every sheet.
                    HStack {
                        Spacer()
                        CloseTile { finish() }
                    }
                    .padding(.top, 8)

                    Spacer().frame(height: 120)
                    if trial { Badge(text: Copy.Paywall.trialBadge(model.store.trialLength), tone: .light) }
                    Text(Copy.Paywall.title).font(Typo.display(34)).foregroundStyle(Palette.onNight).padding(.top, 10)
                    Text(Copy.Paywall.subtitle)
                        .font(Typo.body).foregroundStyle(Palette.onNight.opacity(0.75))
                        .multilineTextAlignment(.center).lineSpacing(3)
                        .padding(.horizontal, 20).padding(.top, 4)

                    // Only tools that exist today. Worship stays free, said right beside the price.
                    VStack(alignment: .leading, spacing: 13) {
                        if FeatureFlags.lock { benefit(Copy.Paywall.benefitApps) }
                        benefit(Copy.Paywall.benefitCircles)
                        benefit(Copy.Paywall.benefitStats)
                    }
                    .padding(.top, 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    Text(Copy.Paywall.alwaysFree)
                        .font(Typo.caption).foregroundStyle(Palette.onNight.opacity(0.7))
                        .multilineTextAlignment(.center).lineSpacing(3)
                        .padding(.top, 16).padding(.horizontal, 8)

                    if trial {
                        TrialTimeline(duration: model.store.trialLength, showReminder: model.store.showsTrialReminder, onNight: true).padding(.top, 20)
                    }

                    if !yearlyPrice.isEmpty || !monthlyPrice.isEmpty {
                        VStack(spacing: 10) {
                            if !yearlyPrice.isEmpty {
                                planCard(.yearly, title: Copy.Paywall.yearly, badge: Copy.Paywall.best,
                                         detail: Copy.Paywall.yearlyDetail(yearlyPrice, trial: model.store.offersTrial ? model.store.trialLength : nil),
                                         price: yearlyPrice, priceNote: Copy.Paywall.yearlyPeriod)
                            }
                            if !monthlyPrice.isEmpty {
                                planCard(.monthly, title: Copy.Paywall.monthly, badge: nil,
                                         detail: Copy.Paywall.noTrial, price: monthlyPrice, priceNote: Copy.Paywall.monthlyPeriod)
                            }
                        }
                        .padding(.top, 22)
                    } else if model.store.isLoading {
                        Text(Copy.Paywall.loading).font(Typo.body).foregroundStyle(Palette.onNight).padding(.top, 22)
                    }
                    if let error = model.store.lastError {
                        Text(error).font(Typo.caption).foregroundStyle(Palette.onNight).padding(.top, 14)
                    }
                    if !selectedAvailable && !model.store.isLoading {
                        Button(Copy.Paywall.retry) { Task { await model.store.load(force: true) } }
                            .buttonStyle(SecondaryButtonStyle()).padding(.top, 10)
                    }

                    HStack(spacing: 18) {
                        Button(Copy.Paywall.restore) { Task { await model.store.restore(); if model.store.hasPlus { finish() } } }
                            .foregroundStyle(Palette.onNight.opacity(0.7))
                        Link(Copy.Paywall.terms, destination: Config.termsURL)
                        Link(Copy.Paywall.privacy, destination: Config.privacyURL)
                    }
                    .font(Typo.caption).foregroundStyle(Palette.onNight.opacity(0.7))
                    .padding(.top, 10)

                    Button(Copy.Paywall.cantAfford) { showCantAfford = true }
                        .font(Typo.captionBold)
                        .foregroundStyle(Palette.saffron)
                        .padding(.top, 14)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            // The button and what it bills stay in view; the plans scroll above them.
            .safeAreaInset(edge: .bottom, spacing: 0) { buyBar }
        }
        .environment(\.layoutDirection, .rightToLeft)
        // The paywall is always the night page: its tokens must be the night ones too.
        .environment(\.colorScheme, .dark)
        // Opened from the night paywall, so it is a night sheet too (sheets don't inherit the
        // paywall's forced appearance by themselves).
        .sheet(isPresented: $showCantAfford) {
            CantAffordSheet { finish() }.paperSheet().environment(\.colorScheme, .dark)
        }
        .task {
            if ScreenshotMode.screen == "paywall-cantafford" { showCantAfford = true }
            Analytics.track(.paywallShown); await model.store.load()
        }
    }

    private var buyBar: some View {
        VStack(spacing: 0) {
            Button {
                Task { await buy() }
            } label: {
                if purchasing { ProgressView().tint(Palette.night) } else {
                    Text(trial ? Copy.Paywall.ctaTrial(model.store.trialLength) : Copy.Paywall.ctaBuy)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(purchasing || !selectedAvailable)

            if selectedAvailable {
                Text(trial ? Copy.Paywall.smallPrintTrial(yearlyPrice, duration: model.store.trialLength)
                     : Copy.Paywall.smallPrint(plan == .yearly ? yearlyPrice : monthlyPrice,
                                               period: plan == .yearly ? Copy.Paywall.yearlyPeriod : Copy.Paywall.monthlyPeriod))
                    .font(Typo.caption).foregroundStyle(Palette.onNight)
                    .multilineTextAlignment(.center).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10).padding(.horizontal, 6)
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 12)
        .padding(.bottom, 6)
        .background(alignment: .top) {
            LinearGradient(colors: [Palette.night.opacity(0), Palette.night], startPoint: .top, endPoint: .bottom)
                .frame(height: 28).offset(y: -28)
        }
        .background(Palette.night.ignoresSafeArea(edges: .bottom))
    }

    private func benefit(_ text: String) -> some View {
        HStack(spacing: 12) {
            CheckDot(kind: .chosen)
            Text(text).font(Typo.body).foregroundStyle(Palette.onNight)
        }
    }

    /// A plan is a choice like any other: the shared option face and tick (OptionBackground).
    private func planCard(_ p: Plan, title: String, badge: String?, detail: String, price: String, priceNote: String) -> some View {
        let selected = plan == p
        return Button { plan = p } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title).font(Typo.ui(17, .bold)).foregroundStyle(Palette.ink)
                        if let badge {
                            Badge(text: badge, tone: .light)
                        }
                    }
                    Text(detail).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(price).font(Typo.ui(20, .bold)).foregroundStyle(Palette.ink)
                    Text(priceNote).font(Typo.small).foregroundStyle(Palette.ink2)
                }
                CheckDot(kind: .chosen, on: selected)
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
