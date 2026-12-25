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

/// The back button, and how far along the steps are: a short thin line in the middle, in ink. (As wide as the page and
/// thick, it was the first thing one saw on every step.)
///
/// `OnboardingFlow` draws it once, over its steps; the page about Plus has one of its own.
struct OnboardingHeader: View {
    /// What it takes at the top of every step, the same as over the page about Plus.
    static let room: CGFloat = 61
    /// Not on the last step, over its painting: full there, the line says nothing.
    var counts = true
    @Environment(\.onboardingNav) private var nav

    var body: some View {
        ZStack {
            if counts {
                let wide: CGFloat = 96
                Capsule().fill(Palette.ink.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Palette.ink).frame(width: max(4, wide * CGFloat(nav.index) / CGFloat(max(1, nav.total))))
                    }
                    .frame(width: wide, height: 4)
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: nav.index)
                    .accessibilityElement()
                    .accessibilityLabel(Copy.Onboarding.step(nav.index, of: nav.total))
            }
            HStack {
                if let back = nav.back { BackTile(action: back).transition(.inTurn) }
                Spacer(minLength: 0)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .frame(height: 53)
    }
}

struct StepRoomKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }

extension EnvironmentValues {
    /// How tall a setup step's room is between the header and the button (`StepScaffold`); 0 anywhere else.
    var stepRoom: CGFloat {
        get { self[StepRoomKey.self] }
        set { self[StepRoomKey.self] = newValue }
    }
    /// An SE: steps are drawn tighter there, so all of them show. (It has 467 points for a step with two buttons and 510
    /// for one with one; the next phone up has 590.)
    var shortStep: Bool { Self.isShort(stepRoom) }
    static func isShort(_ room: CGFloat) -> Bool { room > 0 && room < 540 }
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
    /// What the faded main action waits for, in full ink above it: inside the faded button it can't be read.
    var waiting: String? = nil
    /// The content takes all the room between the title and the button (a picture), instead of
    /// standing in the middle of it.
    var fills = false
    /// The content starts right under the title and stays there: for a step whose content shrinks as it is used, which
    /// would centre itself again at every change.
    var fromTop = false
    @ViewBuilder var content: Content
    @State private var room: CGFloat = 0
    /// A new step replaces the last under VoiceOver without a word: it starts at the question.
    @AccessibilityFocusState private var atTitle: Bool
    private var short: Bool { EnvironmentValues.isShort(room) }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: OnboardingHeader.room)
            ScrollView {
                // A short step stands in the middle of the room it has: held up under the title it leaves the lower
                // half of the screen empty.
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
                            .environment(\.stepRoom, room)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .padding(.top, short ? 14 : 24)
                            .padding(.bottom, short ? 20 : 26)
                    } else {
                        Spacer(minLength: 26).frame(maxHeight: fromTop ? 26 : 120)
                        content
                            .environment(\.stepRoom, room)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Spacer(minLength: 22)
                    }
                }
                .padding(.horizontal, Metrics.gutter)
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
            .padding(.horizontal, -Metrics.gutter)
            if let waiting, primaryDisabled {
                Text(waiting)
                    .font(Typo.captionBold).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    // Clear of the content's fade above it.
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                    .transition(.opacity)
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
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 10)
        .plainPage()
        .onAppear { VoiceOver.later { atTitle = true } }
    }
}
