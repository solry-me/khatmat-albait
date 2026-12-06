import StoreKit
import SwiftUI

/// The completion moment: the arch fills with light and opens. Shown once per day.
struct CompletionView: View {
    @Environment(AppModel.self) private var model
    let kind: AppModel.Celebration
    var dismiss: () -> Void

    @State private var lit = false
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ZStack {
            SkyBackground(phase: .dawn).ignoresSafeArea()
            RadialGradient(colors: [Color(hex: 0xFFE2B8, alpha: lit ? 0.55 : 0), .clear],
                           center: .center, startRadius: 0, endRadius: lit ? 360 : 40)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                ArchProgress(progress: lit ? 1 : 0.6, done: lit)
                    .frame(width: 170, height: 200)
                    .scaleEffect(lit ? 1 : 0.92)
                Text(kind == .khatmah ? Copy.Reader.khatmahDone : Copy.Home.wirdDone)
                    .font(Typo.display(34))
                    .foregroundStyle(Palette.onNight)
                    .multilineTextAlignment(.center)
                    .padding(.top, 30)
                Text(kind == .khatmah ? Copy.Reader.khatmahBody : Copy.Home.accepted)
                    .font(Typo.display(22, bold: false))
                    .foregroundStyle(Palette.onNight.opacity(0.85))
                    .padding(.top, 6)
                if FeatureFlags.lock && model.settings.lockEnabled {
                    Label(Copy.Reader.doneUnlocked, systemImage: "lock.open")
                        .font(Typo.bodyBold)
                        .foregroundStyle(Palette.onNight)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(.white.opacity(0.14), in: Capsule())
                        .padding(.top, 18)
                }
                HStack(spacing: 6) {
                    StarShape().fill(Color(hex: 0xFFE2B8)).frame(width: 12, height: 12)
                    Text(Copy.Home.streak(model.streak)).font(Typo.captionBold).foregroundStyle(Palette.onNight.opacity(0.9))
                }
                .padding(.top, 22)
                Spacer()
                Button(Copy.Reader.keepReading) {
                    dismiss()
                    // Ask for a rating only once the habit is real (3rd completed day), never on install.
                    let completed = model.state.days.values.filter(\.isComplete).count
                    if completed == 3 && ScreenshotMode.screen == nil { requestReview() }
                }
                    .buttonStyle(PrimaryButtonStyle(fill: Palette.onNight, text: Palette.night))
                    .padding(.horizontal, 28)
                    .padding(.bottom, 30)
            }
            .opacity(lit ? 1 : 0)
        }
        .sensoryFeedback(.success, trigger: lit)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) { lit = true }
        }
    }
}
