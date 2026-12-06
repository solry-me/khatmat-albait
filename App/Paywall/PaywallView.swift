import StoreKit
import SwiftUI

/// «بعد وِردك بلس». Tools only; worship is always free. Never forced: there's always «لاحقًا»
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
            LinearGradient(colors: [Color(hex: 0x13142C), Color(hex: 0x1E1D42), Color(hex: 0x3B2F5E), Color(hex: 0x8E5A6E)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            StarField().opacity(0.6).frame(height: 300).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        Spacer()
                        Button(Copy.Common.later) { finish() }
                            .font(Typo.bodyBold)
                            .foregroundStyle(Palette.onNight.opacity(0.7))
                    }
                    .padding(.top, 8)

                    ZStack {
                        ArchShape().fill(Color(hex: 0xFFE2B8, alpha: 0.12))
                        ArchShape().stroke(Color(hex: 0xF0B47A), lineWidth: 2.5)
                        Circle().fill(Color(hex: 0xF0B47A)).frame(width: 18, height: 18).offset(y: 14)
                    }
                    .frame(width: 74, height: 88)
                    .padding(.top, 4)

                    Text(Copy.Paywall.title).font(Typo.display(36)).foregroundStyle(Palette.onNight).padding(.top, 14)
                    Text(Copy.Paywall.subtitle)
                        .font(Typo.body).foregroundStyle(Palette.onNight.opacity(0.75))
                        .multilineTextAlignment(.center).lineSpacing(3)
                        .padding(.horizontal, 20).padding(.top, 4)

                    VStack(alignment: .leading, spacing: 13) {
                        benefit(Copy.Paywall.benefitApps)
                        benefit(Copy.Paywall.benefitCircles)
                        benefit(Copy.Paywall.benefitStats)
                        benefit(Copy.Paywall.benefitSchedules)
                    }
                    .padding(.top, 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)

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
                    .buttonStyle(PrimaryButtonStyle(fill: Color(hex: 0xF0B47A), text: Color(hex: 0x26170C)))
                    .disabled(purchasing)
                    .padding(.top, 18)

                    Text(plan == .yearly ? Copy.Paywall.smallPrintTrial(yearlyPrice)
                                         : Copy.Paywall.smallPrint(monthlyPrice, period: "شهريًا"))
                        .font(.system(size: 11)).foregroundStyle(Palette.onNight.opacity(0.6))
                        .multilineTextAlignment(.center).lineSpacing(2)
                        .padding(.top, 10).padding(.horizontal, 6)

                    HStack(spacing: 18) {
                        Button(Copy.Paywall.restore) { Task { await model.store.restore(); if model.store.hasPlus { finish() } } }
                        Link(Copy.Paywall.terms, destination: Config.termsURL)
                        Link(Copy.Paywall.privacy, destination: Config.privacyURL)
                    }
                    .font(Typo.caption).foregroundStyle(Palette.onNight.opacity(0.7))
                    .padding(.top, 10)

                    Button(Copy.Paywall.cantAfford) { showCantAfford = true }
                        .font(Typo.captionBold)
                        .foregroundStyle(Color(hex: 0xF0B47A))
                        .padding(.top, 14)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $showCantAfford) { CantAffordSheet { finish() } }
        .task { Analytics.track(.paywallShown); await model.store.load() }
    }

    private func benefit(_ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(hex: 0xF0B47A))
                .frame(width: 26, height: 26)
                .background(Color(hex: 0xF0B47A, alpha: 0.16), in: Circle())
            Text(text).font(Typo.body).foregroundStyle(Palette.onNight)
        }
    }

    private func planCard(_ p: Plan, title: String, badge: String?, detail: String, price: String, priceNote: String) -> some View {
        let selected = plan == p
        return Button { plan = p } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title).font(.system(size: 16, weight: .bold))
                        if let badge {
                            Text(badge).font(.system(size: 11, weight: .heavy))
                                .foregroundStyle(Color(hex: 0x2A1B10))
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(Color(hex: 0xF0B47A), in: Capsule())
                        }
                    }
                    Text(detail).font(Typo.caption).opacity(0.7)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(price).font(.system(size: 16, weight: .bold))
                    Text(priceNote).font(Typo.small).opacity(0.7)
                }
            }
            .foregroundStyle(Palette.onNight)
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(selected ? Color(hex: 0xF0B47A, alpha: 0.12) : .white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selected ? Color(hex: 0xF0B47A) : .white.opacity(0.18), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func buy() async {
        guard let product = plan == .yearly ? model.store.yearly : model.store.monthly else { return }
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
        VStack(spacing: 16) {
            Image(systemName: "heart.fill").font(.system(size: 30)).foregroundStyle(Palette.dawn).padding(.top, 10)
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
