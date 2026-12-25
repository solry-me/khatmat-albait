import SwiftUI
import WirdCore

struct WelcomeStep: View {
    var next: () -> Void
    var join: () -> Void
    @State private var appear = false
    /// The words' and the two actions' heights, measured, so the house takes only what they leave.
    @State private var wordsHeight: CGFloat = 170
    @State private var actionsHeight: CGFloat = 150
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { outer in
            // Up to 400 pt of house; on a short phone it gives way so both ways in stay on the first
            // screen (on an SE «عندي رمز دعوة من أهلي» was below the fold, r59). At very large text
            // the house keeps 160 pt and the page scrolls.
            let painting = min(400, max(160, outer.size.height - wordsHeight - actionsHeight - 36))
            ScrollView {
                VStack(spacing: 0) {
                    // Home's own house (the one the user will see every day): afternoon by day, after
                    // Isha by night. No separate hero painting.
                    GeometryReader { g in
                        SkyPainting(moment: .still(scheme == .dark ? .isha : .asr), size: g.size)
                            .frame(width: g.size.width, height: g.size.height)
                            .clipped()
                            .compositingGroup()     // one flat picture, or the sun shows as a square while the step fades
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: painting, alignment: .bottom)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .top) {
                        SkyAbove(moment: .still(scheme == .dark ? .isha : .asr))
                    }
                    // The house settles from a slight zoom and the words rise; with Reduce Motion
                    // they only fade in.
                    .scaleEffect(appear || reduceMotion ? 1 : 1.04)
                    .background(alignment: .top) {
                        GroundFall(painting: .house, moment: .still(scheme == .dark ? .isha : .asr), from: painting * 0.8)
                    }
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            Text(FeatureFlags.lock ? Copy.Onboarding.welcomeTitle : Copy.Onboarding.welcomeTitleNoLock)
                                .font(Typo.display(34))
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.center)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Text(FeatureFlags.lock ? Copy.Onboarding.welcomeBodyWithLock : Copy.Onboarding.welcomeBody)
                                .font(Typo.body)
                                .foregroundStyle(Palette.inkSoft)
                                .multilineTextAlignment(.center)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)    // never cut to one line
                                .padding(.horizontal, 20)
                                .padding(.top, 12)
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
                        Spacer(minLength: 12)
                        VStack(spacing: 0) {
                            Button(Copy.Common.start, action: next)
                                .buttonStyle(PrimaryButtonStyle())
                            Button(Copy.Onboarding.haveCode, action: join)
                                .buttonStyle(SecondaryButtonStyle())
                                .padding(.top, 12)
                            Text(Copy.Onboarding.welcomeFree)
                                .font(Typo.small)
                                .foregroundStyle(Palette.inkSoft)
                                .multilineTextAlignment(.center)
                                .padding(.top, 10)
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { actionsHeight = $0 }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                    .opacity(appear ? 1 : 0)
                    .offset(y: appear || reduceMotion ? 0 : 16)
                }
                // Fills the screen when it fits, so the actions rest at the foot.
                .frame(minHeight: outer.size.height)
                .pullsNoFurther()
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        // The sky runs up behind the status bar (it showed a seam there inside the old fallback).
        .ignoresSafeArea(edges: .top)
        .paintedPage()
        .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.1)) { appear = true } }
    }
}
