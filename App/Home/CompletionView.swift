import StoreKit
import SwiftUI

/// The completion moment: the door swings open onto a lit majlis. Shown once per day.
struct CompletionView: View {
    @Environment(AppModel.self) private var model
    let kind: AppModel.Celebration
    var dismiss: () -> Void

    @State private var opened = false
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: 0x2B1A10).ignoresSafeArea()
            // Images sit in an overlay so their fill size never widens the layout.
            Color.clear
                .overlay(alignment: .top) {
                    ZStack {
                        Image(Art.doorClosed).resizable().scaledToFill().opacity(opened ? 0 : 1)
                        Image(Art.doorOpen).resizable().scaledToFill().opacity(opened ? 1 : 0)
                            .scaleEffect(opened ? 1.0 : 1.06)
                    }
                }
                .clipped()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()
                LinearGradient(colors: [.clear, Color(hex: 0x2B1A10, alpha: 0.85), Color(hex: 0x2B1A10)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 420)
                Color(hex: 0x2B1A10).frame(height: 60)
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                TapeLabel(text: kind == .khatmah ? "ختمة" : Copy.Home.wirdLabel, angle: -4)
                Text(kind == .khatmah ? Copy.Reader.khatmahDone : Copy.Home.wirdDone)
                    .font(Typo.display(36))
                    .foregroundStyle(Palette.onNight)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)
                Text(kind == .khatmah ? Copy.Reader.khatmahBody : Copy.Home.accepted)
                    .font(Typo.display(20, bold: false))
                    .foregroundStyle(Palette.onNight.opacity(0.85))
                    .padding(.top, 4)
                HStack(spacing: 10) {
                    Badge(text: Copy.Home.streak(model.streak), icon: "star.fill")
                    if FeatureFlags.lock && model.settings.lockEnabled {
                        Badge(text: Copy.Home.unlockedNote, fill: Palette.palmSoft, textColor: Palette.ink, icon: "lock.open.fill")
                    }
                }
                .padding(.top, 16)
                Button(Copy.Reader.keepReading) {
                    dismiss()
                    // Ask for a rating only once the habit is real (3rd completed day), never on install.
                    let completed = model.state.days.values.filter(\.isComplete).count
                    if completed == 3 && ScreenshotMode.screen == nil { requestReview() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 26)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .opacity(opened ? 1 : 0)
            .offset(y: opened ? 0 : 20)
        }
        .sensoryFeedback(.success, trigger: opened)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).delay(0.25)) { opened = true }
        }
    }
}
