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

    // Shown when StoreKit can't load products (e.g. screenshots); real prices replace them.
    private let fallbackYearly = "٩٩ ر.س"
    private let fallbackMonthly = "٢٩ ر.س"
    private let fallbackYearlyPerMonth = "٨٫٢٥ ر.س"

    private var yearlyPrice: String { model.store.yearly?.displayPrice ?? fallbackYearly }
    private var monthlyPrice: String { model.store.monthly?.displayPrice ?? fallbackMonthly }
    private var yearlyPerMonth: String {
        guard let y = model.store.yearly else { return fallbackYearlyPerMonth }
        return (y.price / 12).formatted(y.priceFormatStyle)
    }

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

                    Spacer().frame(height: 150)
                    Badge(text: Copy.Paywall.trialBadge, tone: .light)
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
                        if FeatureFlags.lock { benefit(Copy.Paywall.benefitSchedules) }
                    }
                    .padding(.top, 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    Text(Copy.Paywall.alwaysFree + (FeatureFlags.lock ? "" : "\n" + Copy.Paywall.comingSoon))
                        .font(Typo.caption).foregroundStyle(Palette.onNight.opacity(0.7))
                        .multilineTextAlignment(.center).lineSpacing(3)
                        .padding(.top, 16).padding(.horizontal, 8)

                    if plan == .yearly {
                        TrialTimeline(onNight: true).padding(.top, 20)
                    }

                    VStack(spacing: 10) {
                        planCard(.yearly, title: Copy.Paywall.yearly, badge: Copy.Paywall.best,
                                 detail: "\(Copy.Paywall.trialBadge)، ثم \(Copy.Paywall.perYear(yearlyPrice))",
                                 price: yearlyPerMonth, priceNote: "في الشهر")
                        planCard(.monthly, title: Copy.Paywall.monthly, badge: nil,
                                 detail: "بلا تجربة", price: monthlyPrice, priceNote: "في الشهر")
                    }
                    .padding(.top, 22)

                    Button {
                        Task { await buy() }
                    } label: {
                        if purchasing { ProgressView().tint(Palette.night) } else {
                            Text(plan == .yearly ? Copy.Paywall.ctaTrial : Copy.Paywall.ctaBuy)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(purchasing)
                    .padding(.top, 18)

                    Text(plan == .yearly ? Copy.Paywall.smallPrintTrial(yearlyPrice)
                                         : Copy.Paywall.smallPrint(monthlyPrice, period: "شهريًا"))
                        .font(.system(size: 11)).foregroundStyle(Palette.onNight.opacity(0.6))
                        .multilineTextAlignment(.center).lineSpacing(2)
                        .padding(.top, 10).padding(.horizontal, 6)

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
        }
        .environment(\.layoutDirection, .rightToLeft)
        // The paywall is always the night page: its tokens must be the night ones too.
        .environment(\.colorScheme, .dark)
        .sheet(isPresented: $showCantAfford) { CantAffordSheet { finish() }.paperSheet() }
        .task {
            if ScreenshotMode.screen == "paywall-cantafford" { showCantAfford = true }
            Analytics.track(.paywallShown); await model.store.load()
        }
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
                    Text(price).font(Typo.ui(16, .bold)).foregroundStyle(Palette.ink)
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
        guard let product = plan == .yearly ? model.store.yearly : model.store.monthly else { return }
        purchasing = true
        let ok = await model.store.purchase(product)
        purchasing = false
        if ok, let ends = model.store.lastTrialEnd {
            model.settings.trialEndsAt = ends
            await model.rescheduleNotifications()
        }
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
        VStack(spacing: 16) {
            HStack { Spacer(); CloseTile { dismiss() } }
            Text(granted ? Copy.Paywall.cantAffordThanks : Copy.Paywall.cantAffordTitle)
                .font(Typo.display(26)).foregroundStyle(Palette.ink).multilineTextAlignment(.center)
            if !granted {
                Text(Copy.Paywall.cantAffordBody).font(Typo.body).foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.center).lineSpacing(3)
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
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.height(360)])
    }
}
