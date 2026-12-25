import SwiftUI
import WirdCore

/// Which of the painted faces is you: one tap says a man or a woman, and a child, a grown-up or an
/// elder, with no form to fill in (owner, 23 Dec 2026: "They select there age, sex, and thats enough").
/// It is the face the app shows for you from the next step on. It stays on the phone unless you join a
/// house, whose members see it. Passing it over leaves the plain figure.
struct YouStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var face: AvatarKind?

    var body: some View {
        StepScaffold(title: Copy.Onboarding.youTitle, subtitle: Copy.Onboarding.youSubtitle,
                     primary: Copy.Common.next, primaryDisabled: face == nil, secondary: Copy.Common.skip,
                     onPrimary: { model.chooseFace(face); next() },
                     onSecondary: { model.chooseFace(nil); next() }) {
            FaceGrid(selection: $face)
        }
        .onAppear { face = model.myFace }
    }
}

/// Who the plan is for: two tiles side by side, your face against yours with a family's. Yours is the
/// one just chosen, never one the app picked (owner, 23 Dec 2026, of a man's face there for everyone:
/// "what about girls, what if it was a kid?"). The words sit under their picture, so neither hangs on a
/// line of its own.
struct WhoStep: View {
    @Environment(AppModel.self) private var model
    var pick: (Bool) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        StepScaffold(title: Copy.Onboarding.whoTitle, subtitle: Copy.Onboarding.whoSubtitle) {
            // One above the other at large text, where half the page is too narrow for the words.
            let tiles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14))
                                                     : AnyLayout(HStackLayout(spacing: 14))
            tiles {
                tile(title: Copy.Onboarding.whoMe, line: Copy.Onboarding.whoMeLine) { pick(false) } art: {
                    face(model.myFace, 122)
                }
                tile(title: Copy.Onboarding.whoFamily, line: Copy.Onboarding.whoFamilyLine) { pick(true) } art: { family }
            }
            .fixedSize(horizontal: false, vertical: true)       // both as tall as the taller
        }
    }

    /// You in front, two of yours behind.
    private var family: some View {
        let others = Self.house(of: model.myFace)
        return ZStack {
            face(others.0, 80).offset(x: 32, y: -28)
            face(others.1, 80).offset(x: -32, y: -28)
            face(model.myFace, 80).offset(y: 28)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Two who would be reading with you: a child's parents, a parent's other half and a child, a
    /// grandparent's other half and a grandchild.
    private static func house(of face: AvatarKind?) -> (AvatarKind, AvatarKind) {
        switch face {
        case .baba: return (.mama, .daughter)
        case .mama: return (.baba, .son)
        case .jadd: return (.jaddah, .son)
        case .jaddah: return (.jadd, .daughter)
        case .son, .daughter, nil: return (.baba, .mama)
        }
    }

    private func face(_ kind: AvatarKind?, _ size: CGFloat) -> some View {
        Avatar(name: "", kind: kind, size: size, ring: Palette.card)
    }

    private func tile<Art: View>(title: String, line: String, action: @escaping () -> Void,
                                 @ViewBuilder art: () -> Art) -> some View {
        // Smaller at large text, so the second choice shows its name on the first screen.
        let large = typeSize.isAccessibilitySize
        return Button(action: action) {
            VStack(spacing: 0) {
                art().frame(height: 142)
                    .scaleEffect(large ? 0.6 : 1).frame(height: large ? 88 : 142)
                    .accessibilityHidden(true)
                Text(title).font(Typo.display(24)).foregroundStyle(Palette.ink)
                    .padding(.top, large ? 6 : 16)
                Text(line).font(Typo.ui(14)).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, large ? 6 : 22).padding(.bottom, large ? 6 : 20)
            .panel(padding: 14)       // a route to choose: flat (only the main button is raised)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

/// The name the family will see, under the face it goes with (chosen two steps back; without one, the
/// first letter of the name as it is typed).
struct NameStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var name = ""
    /// The name was refused (`NameFilter`), until it is typed again.
    @State private var refused = false
    @FocusState private var focused: Bool

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        StepScaffold(title: Copy.Onboarding.nameTitle, subtitle: Copy.Onboarding.nameSubtitle,
                     primary: Copy.Common.next, primaryDisabled: trimmed.isEmpty || refused,
                     secondary: Copy.Common.skip,
                     onPrimary: save, onSecondary: { focused = false; next() },
                     waiting: refused ? Copy.Circle.nameRefused : nil) {
            VStack(spacing: 18) {
                Avatar(name: trimmed, kind: model.myFace, size: 112, ring: Palette.card)
                    .modifier(CardShadow())
                // One box, as in the family forms (it used to sit inside a second outlined card).
                TextField(text: $name, prompt: Text(Copy.Onboarding.namePlaceholder).foregroundStyle(Palette.placeholder)) {
                    Text(Copy.Onboarding.nameTitle)
                }
                    .accessibilityLabel(Copy.Onboarding.nameTitle)
                    .font(Typo.display(22, bold: false))
                    .multilineTextAlignment(.center)
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit { if !trimmed.isEmpty { save() } }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 60)
                    .frosted(radius: 18)
                // Privacy is the raised hand, as on the reminders step: in this app a padlock is the lock.
                Label(Copy.Onboarding.namePrivacy, systemImage: "hand.raised.fill")
                    .font(Typo.small).foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: name) { _, _ in refused = false }
        .onAppear {
            name = model.settings.displayName
            // With VoiceOver the question is read first, and the keyboard comes when it is asked for.
            if ScreenshotMode.screen == nil { focused = name.isEmpty && !UIAccessibility.isVoiceOverRunning }
        }
    }

    private func save() {
        guard !NameFilter.refuses(trimmed, cutTo: CircleService.memberNameLimit) else {
            refused = true
            focused = true      // the keyboard's own key had put it away
            VoiceOver.say(Copy.Circle.nameRefused)
            return
        }
        model.settings.displayName = trimmed
        focused = false     // the keyboard goes with the step, not after it
        next()
    }
}
