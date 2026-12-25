import SwiftUI

struct OnboardingNav {
    var index = 0
    var total = 1
    var back: (() -> Void)?
}

private struct OnboardingNavKey: EnvironmentKey {
    static let defaultValue = OnboardingNav()
}

extension EnvironmentValues {
    var onboardingNav: OnboardingNav {
        get { self[OnboardingNavKey.self] }
        set { self[OnboardingNavKey.self] = newValue }
    }
}

/// Back button and how far along the steps are: a bright line on a quiet one, in ink, like the tab
/// bar's bright tab (owner, 23 Dec 2026: brightness, not the primary colour). The deep amber it was
/// read as brown.
///
/// `OnboardingFlow` draws it once, over its steps; the page about Plus has one of its own.
struct OnboardingHeader: View {
    /// What it takes at the top of every step, the same as over the page about Plus.
    static let room: CGFloat = 61
    @Environment(\.onboardingNav) private var nav

    var body: some View {
        HStack(spacing: 14) {
            if let back = nav.back {
                BackTile(action: back).transition(.inTurn)
            }
            ReadingProgressBar(fraction: Double(nav.index) / Double(max(1, nav.total)), fill: Palette.ink,
                               track: Palette.ink.opacity(0.3), height: 8)
                .environment(\.layoutDirection, .rightToLeft)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: nav.index)
            .accessibilityElement()
            .accessibilityLabel(Copy.Onboarding.step(nav.index, of: nav.total))
        }
        .frame(height: 53)
    }
}

struct ShortStepKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Whether a setup step's room is a short phone's (`StepScaffold`).
    var shortStep: Bool {
        get { self[ShortStepKey.self] }
        set { self[ShortStepKey.self] = newValue }
    }
}

/// Shared layout: the header's room, a centred title and subtitle, content, and the buttons pinned at the
/// bottom. No picture for its own sake: each step's content is its picture.
struct StepScaffold<Content: View>: View {
    let title: String
    /// Said instead of a title that teaches a gesture VoiceOver has for itself.
    var spokenTitle: String?
    var subtitle: String?
    var primary: String?
    var primaryDisabled = false
    var secondary: String?
    var onPrimary: () -> Void = {}
    /// Nil while there is nothing to pass over: the second button goes and its place stays, or the main one dropped
    /// just as it lit up.
    var onSecondary: (() -> Void)?
    /// What the faded main action waits for, in full ink above it: inside the faded button it
    /// measured 2.8:1 (r39 #7).
    var waiting: String? = nil
    /// A line said quietly above the main action.
    var footnote: String? = nil
    /// The content takes all the room between the title and the button (a picture), instead of
    /// standing in the middle of it.
    var fills = false
    /// The content starts right under the title and stays there: for a step whose content shrinks as it
    /// is used, which centred itself again at every change (owner, 23 Dec 2026: "swping makes the top
    /// verse go down and the bottom ones go up").
    var fromTop = false
    @ViewBuilder var content: Content
    @State private var room: CGFloat = 0
    /// A new step replaces the last under VoiceOver without a word: it starts at the question.
    @AccessibilityFocusState private var atTitle: Bool
    /// An SE: steps are drawn tighter there, so all of them show.
    private var short: Bool { room > 0 && room < 480 }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: OnboardingHeader.room)
            ScrollView {
                // A short step stands in the middle of the room it has. Held up under the title it
                // left the lower half of the screen empty (owner, 20 Dec 2026: "horrible").
                VStack(spacing: 0) {
                    Text(title).font(Typo.display(30)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(spokenTitle ?? title)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($atTitle)
                        .padding(.top, short ? 20 : 40)
                    if let subtitle {
                        Text(subtitle).font(Typo.ui(16, .medium)).foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)
                            .padding(.horizontal, 8)
                    }
                    if fills {
                        content
                            .environment(\.shortStep, short)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .padding(.top, short ? 14 : 24)
                            .padding(.bottom, short ? 20 : 26)
                    } else {
                        Spacer(minLength: 26).frame(maxHeight: fromTop ? 26 : 120)
                        content
                            .environment(\.shortStep, short)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 22)
                    }
                }
                .padding(.horizontal, 20)
                .frame(minHeight: room)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            // Long steps melt into the footer instead of being cut by it.
            .mask(VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 22)
            })
            // Edge to edge: at the page's gutters the scroll view cut the cards' soft shadows into
            // hard vertical lines. After the mask, which would otherwise stop at the gutters itself.
            .padding(.horizontal, -20)
            if let waiting, primaryDisabled {
                Text(waiting)
                    .font(Typo.captionBold).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    // Clear of the verses' fade above it: it sat on the fading third verse (r41 #11).
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
            if let footnote {
                Text(footnote)
                    .font(Typo.caption).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 14)
            }
            if let primary {
                Button(primary, action: onPrimary)
                    // Waiting reads as waiting the app's one way: the main button fades (CONSISTENCY).
                    // What it waits for is said above it in full ink (`waiting`), not on the faded
                    // glass.
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(primaryDisabled)
                    .animation(.easeInOut(duration: 0.2), value: primaryDisabled)
            }
            if let secondary {
                Button(secondary) { onSecondary?() }
                    .buttonStyle(QuietButtonStyle())
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                    .opacity(onSecondary == nil ? 0 : 1)
                    .disabled(onSecondary == nil)
                    .accessibilityHidden(onSecondary == nil)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .plainPage()
        .onAppear { VoiceOver.later { atTitle = true } }
    }
}
