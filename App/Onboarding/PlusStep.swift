import SwiftUI

/// The last step sells, plainly: one promise, what Plus brings, and a way on that costs
/// nothing, in sight. (It was two small grey cards and «البدء مجانًا»; owner, 23 Dec 2026:
/// "you make the screen look the most underwhelming".)
struct PlusStep: View {
    @Environment(AppModel.self) private var model
    var done: () -> Void
    @State private var paywall = false

    var body: some View {
        PlusPage(headline: Copy.Paywall.headline, headroom: 24) {
            OnboardingHeader().padding(.top, 8).padding(.horizontal, 20)
        } card: { row in
            PlusBenefits(row: row)
        } foot: {
            VStack(spacing: 0) {
                Button(model.store.offersTrial ? Copy.Paywall.freeFor(model.store.trialLength) : Copy.Paywall.seeOptions) { paywall = true }
                    .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
                Button(Copy.Onboarding.continueFree, action: done)
                    .buttonStyle(QuietButtonStyle())
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        .task { await model.store.load() }
        .onAppear { VoiceOver.screenChanged() }
        .sheet(isPresented: $paywall) { PaywallView(onFinish: { paywall = false; done() }, fromSetup: true).plusSheet() }
    }
}
