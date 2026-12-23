import FamilyControls
import SwiftUI
import WirdCore

/// Setup: only what the app needs to start (who it's for, a goal, the city, the prayers to read
/// after), a first taste of reading, the reminders, then free vs Plus. Each step changes something
/// in the app. It was sixteen screens after Sukoon's flow; a quiz whose answers changed nothing,
/// phone hours the shipping app does nothing about, and the plan shown twice are gone (23 Dec 2026).
/// Invited relatives go straight to joining the house, then their own goal.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, you, who, name, goal, location, plan, tryIt, notify, lock, plus

        init?(screen: String) {
            if screen.hasPrefix("onboarding-who") { self = .who; return }      // "-girl", "-grandpa", "-none"
            if screen.hasPrefix("onboarding-you") { self = .you; return }
            if screen.hasPrefix("onboarding-name") { self = .name; return }
            let map: [String: Step] = [
                "onboarding-welcome": .welcome,
                "onboarding-goal": .goal, "onboarding-location": .location, "onboarding-plan": .plan,
                "onboarding-try": .tryIt, "onboarding-notify": .notify, "onboarding-lock": .lock,
                "onboarding-plus": .plus,
            ]
            guard let step = map[screen] else { return nil }
            self = step
        }
    }

    enum Intent { case me, family, join }

    @Environment(AppModel.self) private var model
    @State var startStep: Step
    @Binding var pendingJoinCode: String?
    @State private var joining = false
    @State private var step: Step = .welcome
    @State private var choice: GoalChoice = .khatmahs(1)
    @State private var goalDay: DayKey?
    @State private var intent: Intent = .me

    /// The steps this person walks through. The name is for the family to see, so reading alone
    /// doesn't ask it (the house asks when one is made); an invited relative has just given it.
    private var path: [Step] {
        let steps: [Step]
        switch intent {
        case .me: steps = [.welcome, .you, .who, .goal, .location, .plan, .tryIt, .notify, .lock, .plus]
        case .family: steps = [.welcome, .you, .who, .name, .goal, .location, .plan, .tryIt, .notify, .lock, .plus]
        case .join: steps = [.welcome, .goal, .location, .plan, .notify, .lock, .plus]
        }
        // The lock step appears once the lock exists (FeatureFlags.lock).
        return FeatureFlags.lock ? steps : steps.filter { $0 != .lock }
    }

    var body: some View {
        let index = path.firstIndex(of: step) ?? 0
        // Membership is already confirmed. Back from the plan can edit the goal, never rejoin.
        let back: (() -> Void)? = index > 0 && !(intent == .join && step == .goal) ? { go(path[index - 1]) } : nil
        ZStack {
            switch step {
            case .welcome:
                WelcomeStep(next: { intent = .me; go(.you) }, join: { joining = true })
            case .you: YouStep(next: advance)
            case .who:
                WhoStep { family in
                    intent = family ? .family : .me
                    advance()
                }
            case .name: NameStep(next: advance)
            case .goal: GoalStep(choice: $choice, forFamily: intent != .me, next: advance)
            case .location: LocationStep(next: advance)
            case .plan: PlanStep(choice: $choice, next: advance)
            case .tryIt: TryItStep(next: advance)
            case .notify: NotifyStep(next: advance)
            case .lock: LockStep(next: advance)
            case .plus: PlusStep { finish() }
            }
        }
        .environment(\.onboardingNav, OnboardingNav(index: index, total: path.count - 1, back: back))
        .sheet(isPresented: $joining) {
            JoinCircleSheet(pendingJoinCode: $pendingJoinCode) {
                model.settings.pendingIntent = "joined"
                continueAfterJoin()
            }
            .paperSheet()
        }
        // A link received later in setup waits for the Family tab, preserving the current step.
        .onChange(of: pendingJoinCode, initial: true) { _, code in
            if code != nil, step == .welcome, model.settings.pendingIntent != "joined" { joining = true }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
        .onAppear {
            step = startStep
            if model.ramadanWindow == nil { choice = .daily(5) }
            if ScreenshotMode.screen != nil {
                intent = .family
                if ScreenshotMode.screen == "onboarding-join" { joining = true }
            } else if model.settings.pendingIntent == "joined" {
                continueAfterJoin()
            }
        }
    }

    private func continueAfterJoin() {
        intent = .join
        go(.goal)
    }

    private func go(_ next: Step) {
        withAnimation { step = next }
    }

    private func advance() {
        guard let i = path.firstIndex(of: step), i + 1 < path.count else { finish(); return }
        // Choosing a city after the goal can change the reading day, as can a reset while
        // onboarding is open. Confirm a replacement before applying a now-unavailable plan.
        if step.rawValue >= Step.goal.rawValue {
            model.tick()
            // The plan step can change a daily goal's pages too.
            if step == .goal || step == .plan || goalDay != model.today {
                if case .khatmahs(let n) = choice, !model.ramadanKhatmahChoices.contains(n) {
                    choice = model.ramadanWindow != nil ? .khatmahs(1) : .daily(5)
                    go(.goal)
                    return
                }
                applyGoal()
                goalDay = model.today
            }
        }
        go(path[i + 1])
    }

    private func applyGoal() {
        switch choice {
        case .daily(let pages):
            model.setGoal(.daily(pages: pages))
            model.settings.scheduledGoal = nil
        case .khatmahs(let n):
            model.chooseRamadanGoal(count: n, warmUp: true)
        }
    }

    private func finish() {
        switch intent {
        case .family: model.settings.pendingIntent = "family"
        case .join: break // Already joined. Open the house once without another form.
        case .me: model.settings.pendingIntent = nil
        }
        model.settings.onboardingDone = true
        Analytics.track(.onboardingDone, ["path": intent == .join ? "join" : (intent == .family ? "family" : "me")])
    }
}

enum GoalChoice: Hashable {
    case khatmahs(Int)
    case daily(Int)
}

// MARK: Navigation chrome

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
private struct OnboardingHeader: View {
    @Environment(\.onboardingNav) private var nav

    var body: some View {
        HStack(spacing: 14) {
            if let back = nav.back {
                BackTile(action: back)
            }
            ReadingProgressBar(fraction: Double(nav.index) / Double(max(1, nav.total)), fill: Palette.ink,
                               track: Palette.ink.opacity(0.3), height: 8)
                .environment(\.layoutDirection, .rightToLeft)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: nav.index)
            .accessibilityElement()
            .accessibilityLabel(Copy.Home.progress(nav.index, nav.total))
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

/// Shared layout: header, a centred title and subtitle, content, and the buttons pinned at the
/// bottom. No picture for its own sake: each step's content is its picture.
private struct StepScaffold<Content: View>: View {
    let title: String
    var subtitle: String?
    var primary: String?
    var primaryDisabled = false
    var secondary: String?
    var onPrimary: () -> Void = {}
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
    /// An SE: steps are drawn tighter there, so all of them show.
    private var short: Bool { room > 0 && room < 480 }

    var body: some View {
        VStack(spacing: 0) {
            OnboardingHeader().padding(.top, 8)
            ScrollView {
                // A short step stands in the middle of the room it has. Held up under the title it
                // left the lower half of the screen empty (owner, 20 Dec 2026: "horrible").
                VStack(spacing: 0) {
                    Text(title).font(Typo.display(30)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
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
            if let secondary, let onSecondary {
                Button(secondary, action: onSecondary)
                    .buttonStyle(QuietButtonStyle())
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
        .plainPage()
    }
}

// MARK: Steps

private struct WelcomeStep: View {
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
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: painting, alignment: .bottom)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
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

/// Which of the painted faces is you: one tap says a man or a woman, and a child, a grown-up or an
/// elder, with no form to fill in (owner, 23 Dec 2026: "They select there age, sex, and thats enough").
/// It is the face the app shows for you from the next step on. It stays on the phone unless you join a
/// house, whose members see it. Passing it over leaves the plain figure.
private struct YouStep: View {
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
private struct WhoStep: View {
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
        Button(action: action) {
            VStack(spacing: 0) {
                art().frame(height: 142).accessibilityHidden(true)
                Text(title).font(Typo.display(24)).foregroundStyle(Palette.ink)
                    .padding(.top, 16)
                Text(line).font(Typo.ui(14)).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 22).padding(.bottom, 20)
            .panel(padding: 14)       // a route to choose: flat (only the main button is raised)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

/// The name the family will see, under the face it goes with (chosen two steps back; without one, the
/// first letter of the name as it is typed).
private struct NameStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        StepScaffold(title: Copy.Onboarding.nameTitle, subtitle: Copy.Onboarding.nameSubtitle,
                     primary: Copy.Common.next, primaryDisabled: trimmed.isEmpty,
                     secondary: Copy.Common.skip,
                     onPrimary: save, onSecondary: next) {
            VStack(spacing: 18) {
                Avatar(name: trimmed, kind: model.myFace, size: 112, ring: Palette.card)
                    .modifier(CardShadow())
                // One box, as in the family forms (it used to sit inside a second outlined card).
                TextField(text: $name, prompt: Text(Copy.Onboarding.namePlaceholder).foregroundStyle(Palette.placeholder)) {
                    Text(Copy.Onboarding.nameTitle)
                }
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
            }
        }
        .onAppear {
            name = model.settings.displayName
            if ScreenshotMode.screen == nil { focused = name.isEmpty }
        }
    }

    private func save() {
        model.settings.displayName = trimmed
        next()
    }
}

/// How much: four large numbers, each with where it leads. One tap, nothing to read first. (It was a card
/// already ticked, with small chips under it and a line explaining both.) Before and in Ramadan the
/// numbers are khatmahs, and the last tile is the plain daily reading.
private struct GoalStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.shortStep) private var short
    @Binding var choice: GoalChoice
    /// Family or invited: say this is one's own reading, apart from the house's shared khatmah.
    var forFamily = false
    var next: () -> Void

    private struct Tile: Identifiable {
        let choice: GoalChoice, number: Int, noun: String, line: String
        var id: GoalChoice { choice }
    }

    private var tiles: [Tile] {
        if let window = model.ramadanWindow {
            let days = window.end.days(since: window.start) + 1
            return model.ramadanKhatmahChoices.map { n in
                Tile(choice: .khatmahs(n), number: n, noun: Copy.Onboarding.khatmahNoun(n),
                     line: Copy.Onboarding.planLine(WirdPlanner.pagesPerDay(khatmahs: n, days: days)))
            } + [Tile(choice: daily ?? .daily(5), number: dailyPages ?? 5, noun: Copy.Common.pageNoun(dailyPages ?? 5),
                      line: Copy.Onboarding.everyDay)]
        }
        return [2, 5, 10, 20].map {
            Tile(choice: .daily($0), number: $0, noun: Copy.Common.pageNoun($0), line: Copy.Onboarding.khatmahEvery($0))
        }
    }

    private var dailyPages: Int? { if case .daily(let p) = choice { return p } else { return nil } }
    private var daily: GoalChoice? { dailyPages.map { .daily($0) } }

    var body: some View {
        StepScaffold(title: model.ramadanWindow != nil ? Copy.Onboarding.goalRamadanTitle : Copy.Onboarding.goalTitle,
                     subtitle: forFamily ? Copy.Onboarding.goalSubtitleFamily : nil,
                     primary: Copy.Common.next, onPrimary: next) {
            let tiles = tiles
            VStack(spacing: 12) {
                ForEach(Array(stride(from: 0, to: tiles.count, by: 2)), id: \.self) { i in
                    HStack(spacing: 12) {
                        ForEach(tiles[i..<min(i + 2, tiles.count)]) { tile($0) }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .sensoryFeedback(.selection, trigger: choice)
        }
    }

    private func tile(_ item: Tile) -> some View {
        let chosen = choice == item.choice
        return Button { choice = item.choice } label: {
            VStack(spacing: 0) {
                Text(item.number.ar).font(Typo.display(64)).padding(.vertical, -10)      // Baloo's tall line box
                Text(item.noun).font(Typo.display(18))
                Text(item.line).font(Typo.ui(14)).foregroundStyle(Palette.ink2).padding(.top, 2)
            }
            .foregroundStyle(Palette.ink)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.vertical, 18).padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frosted(radius: 30, tint: chosen ? Palette.saffronSoft.opacity(0.85) : nil)
            .animation(.easeOut(duration: 0.15), value: chosen)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.number.ar) \(item.noun)، \(item.line)")
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }
}

/// The day's pages, prayer by prayer, with a total that answers every tap.
private struct PlanStep: View {
    @Environment(AppModel.self) private var model
    @Binding var choice: GoalChoice
    var next: () -> Void

    private var isKhatmah: Bool { if case .khatmahs = choice { return true } else { return false } }

    private var pages: Int {
        switch choice {
        case .daily(let p): return p
        case .khatmahs(let n):
            guard let w = model.ramadanWindow else { return 5 }
            return WirdPlanner.target(for: .khatmah(count: n, start: w.start, end: w.end),
                                      on: w.start, pagesReadBefore: 0)
        }
    }

    /// A khatmah chosen before Ramadan: these pages start on 1 Ramadan, and until then it's the warm-up.
    private var beforeRamadan: Bool {
        guard case .khatmahs = choice, let w = model.ramadanWindow else { return false }
        return model.today < w.start
    }

    var body: some View {
        let split = WirdPlanner.prayerSplit(pages, over: model.settings.readingSlots, shares: model.settings.shares)
        StepScaffold(title: Copy.Onboarding.planTitle, primary: Copy.Common.next, onPrimary: next) {
            VStack(spacing: 20) {
                DayTotal(pages: pages, caption: beforeRamadan ? Copy.Onboarding.inADayOfRamadan : Copy.Onboarding.inADay)
                PagesPerPrayer(split: split, keepsTotal: isKhatmah) { new in
                    model.settings.setPages(new)
                    if !isKhatmah { choice = .daily(new.reduce(0, +)) }
                }
                if beforeRamadan {
                    NoteLine(text: Copy.Onboarding.planRamadanNote, size: 14, color: Palette.inkSoft)
                }
            }
        }
    }
}

/// Surat al-ʿAsr, one ayah per card (Tanzil text, verbatim): the mushaf's own card and its own swipe. Three
/// short bars count the verses as they go; at three, that is all there is to it. (The house used to appear
/// here with its door open: a picture for its own sake; owner, 23 Dec 2026.)
private struct TryItStep: View {
    var next: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @AppStorage(VerseCard.learnedKey) private var marked = 0
    @State private var read: Set<Int> = []
    @State private var focus = 1

    private let sura = 103

    var body: some View {
        let quran = model.quran
        let count = quran.sura(sura).ayas
        let done = read.count == count
        StepScaffold(title: Copy.Onboarding.tryTitle,
                     primary: Copy.Common.next, primaryDisabled: !done,
                     // Never a compulsory puzzle: the trial can be passed over.
                     secondary: done ? nil : Copy.Common.skip, onPrimary: next, onSecondary: done ? nil : next,
                     fromTop: true) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0..<count, id: \.self) { i in
                        Capsule().fill(i < read.count ? Palette.palmDeep : Palette.ink.opacity(0.16))
                            .frame(width: 54, height: 7)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, -8).padding(.bottom, 14)
                .accessibilityHidden(true)
                if done {
                    VStack(spacing: 18) {
                        Image(systemName: "checkmark").font(.system(size: 50, weight: .heavy))
                            .foregroundStyle(Palette.onAccent)
                            .frame(width: 116, height: 116)
                            .background(Palette.palm, in: Circle())
                            .accessibilityHidden(true)
                        Text(Copy.Onboarding.tryDone).font(Typo.display(27)).foregroundStyle(Palette.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 70)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.7).combined(with: .opacity))
                } else {
                    ForEach(1...count, id: \.self) { aya in
                        if !read.contains(aya) {
                            let mark = {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.86)) {
                                    _ = read.insert(aya)
                                    focus = (1...count).first { !read.contains($0) } ?? count
                                }
                                marked += 1
                            }
                            VerseCard(number: aya, text: quran.displayParts(VerseRef(sura, aya)).body,
                                      current: focus == aya, night: scheme == .dark, fontSize: 25,
                                      teaches: focus == aya && read.isEmpty, saysHow: false,
                                      select: { focus = aya }, markRead: focus == aya ? mark : nil)
                                .transition(.opacity)
                        }
                    }
                }
            }
            .sensoryFeedback(.success, trigger: done) { _, now in now }
        }
    }
}

/// Where you are, for the prayer times: two large ways to say it and nothing else. The strip of prayers it
/// used to show (Makkah's, before anyone had chosen) looked like the question already answered (owner, 23
/// Dec 2026: "it wasnt clear what this wanted").
private struct LocationStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var picking = false
    @State private var locator = LocationService()

    var body: some View {
        let chosen = model.settings.location?.cityName
        StepScaffold(title: Copy.Onboarding.locationTitle, subtitle: Copy.Onboarding.locationBody) {
            VStack(spacing: 14) {
                way(symbol: "location.fill", title: Copy.Onboarding.useMyLocation, line: Copy.Onboarding.useMyLocationLine,
                    leads: true, busy: locator.locating) {
                    locator.locate { fix in
                        guard let fix else { picking = true; return }
                        model.settings.location = fix
                        next()
                    }
                }
                .disabled(locator.locating)
                way(symbol: "magnifyingglass", title: Copy.Onboarding.pickCity, line: chosen ?? Copy.Onboarding.pickCityLine,
                    leads: false, busy: false) {
                    locator.cancel()
                    picking = true
                }
            }
        }
        .onDisappear { locator.cancel() }
        .sheet(isPresented: $picking) {
            CityPicker(current: chosen) { city in
                locator.cancel()
                model.settings.location = city.location
                picking = false
                next()
            }
            .paperSheet()
        }
    }

    /// The first in the main button's saffron: it is the quick answer.
    private func way(symbol: String, title: String, line: String, leads: Bool, busy: Bool,
                     action: @escaping () -> Void) -> some View {
        let ink = leads ? Palette.onAccent : Palette.ink
        return Button(action: action) {
            HStack(spacing: 16) {
                Group {
                    if busy { ProgressView().tint(ink) } else {
                        Image(systemName: symbol).font(.system(size: 23, weight: .bold)).foregroundStyle(ink)
                    }
                }
                .frame(width: 56, height: 56)
                .background(leads ? Palette.onAccent.opacity(0.1) : Palette.well, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(Typo.display(22)).foregroundStyle(ink)
                    Text(line).font(Typo.ui(14)).foregroundStyle(ink.opacity(leads ? 0.85 : 0.8))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.system(size: 15, weight: .bold)).foregroundStyle(ink.opacity(0.8))
            }
            .padding(.horizontal, 18).padding(.vertical, 20)
            .background {
                if leads { RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Palette.saffron) }
            }
            .modifier(OptionalFrost(on: !leads))
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

private struct OptionalFrost: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.frosted(radius: 30) } else { content }
    }
}

struct CityPicker: View {
    /// The city chosen now, if any: it carries the chosen tick.
    var current: String? = nil
    /// Finding the phone's own place, as the list's first row (settings; onboarding asks before it).
    var here: ((PrayerLocation) -> Void)? = nil
    var pick: (Cities.City) -> Void
    @State private var query = ""
    @State private var locator = LocationService()
    @State private var unknown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: Copy.Onboarding.pickCity)
                .padding(.horizontal, Metrics.gutter).padding(.top, 22)
            // The app's placeholder ink (the system's grey prompt was unmeasured on the white field).
            TextField(text: $query, prompt: Text(Copy.Common.search).foregroundStyle(Palette.placeholder)) { Text(Copy.Common.search) }
                .font(Typo.body)
                .padding(14)
                .frosted(radius: 24)
                .padding(.horizontal, Metrics.gutter)
            if let here, query.isEmpty {
                GroupCard {
                    ActionRow(symbol: "location.fill", title: locator.locating ? Copy.Settings.locating : Copy.Onboarding.useMyLocation,
                              subtitle: unknown ? Copy.Onboarding.locationUnknown : nil) {
                        unknown = false
                        locator.locate { fix in if let fix { here(fix) } else { unknown = true } }
                    }
                    .disabled(locator.locating)
                }
                .padding(.horizontal, Metrics.gutter)
            }
            // The app's own group card and rows (dashed between), not the system list.
            ScrollViewReader { proxy in
                ScrollView {
                    let list = Cities.all.filter { query.isEmpty || $0.name.contains(query) }
                    GroupCard {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { i, city in
                                if i > 0 { DashedDivider() }
                                Button { pick(city) } label: {
                                    ListRow(title: city.name, icon: { EmptyView() }) {
                                        if city.name == current { ListCheck(kind: .chosen) }
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(city.name == current ? .isSelected : [])
                                .id(city.id)
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                // Opens at the city already chosen.
                .onAppear {
                    if let city = Cities.all.first(where: { $0.name == current }) { proxy.scrollTo(city.id, anchor: .center) }
                }
            }
        }
        .onDisappear { locator.cancel() }
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// The lock, primed before iOS asks: what it does, what it never does, and that Apple asks twice.
/// Then Screen Time access, then the app picker.
private struct LockStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var selectionIssue: String?

    var body: some View {
        StepScaffold(title: Copy.Lock.stepTitle, subtitle: Copy.Lock.stepSubtitle,
                     primary: Copy.Lock.stepPrimary, secondary: Copy.Common.later,
                     onPrimary: { Task { await enable() } }, onSecondary: next) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Copy.Lock.stepPoints, id: \.self) { point in
                        HStack(alignment: .top, spacing: 10) {
                            ListCheck(kind: .chosen).padding(.top, 3)
                            Text(point).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel(padding: 16)
                if let issue = selectionIssue ?? model.lock.lastError {
                    Text(issue).font(Typo.caption).foregroundStyle(Palette.red)
                }
                Label(Copy.Lock.stepNote, systemImage: "info.circle.fill")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .familyActivityPicker(isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            guard !open else { return }
            guard model.lock.choose(draft, premium: model.isPremium) else {
                model.settings.lockEnabled = false
                selectionIssue = Copy.Lock.selectionTooLarge
                return
            }
            guard model.lock.chosenCount > 0 else {
                model.settings.lockEnabled = false
                selectionIssue = Copy.Lock.selectionEmpty
                return
            }
            model.settings.lockEnabled = true
            model.syncLock()
            Analytics.track(.lockEnabled)
            next()
        }
    }

    private func enable() async {
        selectionIssue = nil
        guard model.lock.live else {
            model.settings.lockEnabled = true
            model.syncLock()
            next()
            return
        }
        await model.lock.requestAccess()
        if model.lock.access == .approved {
            draft = model.lock.selection
            picking = true
        } else {
            model.settings.lockEnabled = false
            selectionIssue = Copy.Lock.accessFailed
        }
    }
}

private struct NotifyStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.notifyTitle, subtitle: Copy.Onboarding.notifyBody,
                     primary: Copy.Onboarding.notifyAllow, secondary: Copy.Common.later,
                     onPrimary: {
                         Task {
                             await model.updateNotificationPermission(request: true)
                             model.settings.prayerReminders = true
                             model.settings.readingEnabled = true
                             next()
                         }
                     },
                     onSecondary: {
                         model.settings.prayerReminders = false
                         model.settings.readingEnabled = false
                         next()
                     },
                     footnote: Copy.Onboarding.notifyNoAds, fills: true) {
            LockScreenPreview()
        }
    }
}

/// What the reminders look like where they arrive: the phone's lock screen in the evening, with the
/// two that would be on it. Isha's, with the pages to read after it, and an hour later the evening's,
/// which only comes while pages are left. The times are this city's own. (They were two white cards on
/// the page; owner, 23 Dec 2026: "those look like normal card not really notification cards".)
private struct LockScreenPreview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.shortStep) private var short
    /// How many have arrived.
    @State private var arrived = ScreenshotMode.screen == nil ? 0 : 2

    var body: some View {
        let isha = model.prayerDayTimes?.time(.isha)
        let evening = isha.map { $0.addingTimeInterval(60 * 60) }       // as ReminderPlanner has it
        // With no pages due at Isha the preview is the plain prayer line, never «بعدها ٠ صفحة».
        let pages = model.prayerSplit.last ?? 0
        VStack(spacing: 0) {
            VStack(spacing: -6) {
                Text(ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.civilToday.startDate(in: model.timeZone), tz: model.timeZone))
                    .font(Typo.ui(16, .medium))
                Text(verbatim: evening.map { Self.dial($0, model.timeZone) } ?? "٩:٣٠")
                    .font(Typo.display(short ? 54 : 76)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .padding(.vertical, -8)
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .combine)
            Spacer(minLength: short ? 8 : 22)
            VStack(spacing: 8) {
                if arrived > 1 {
                    banner(title: Copy.Notify.wirdTitle, body: Copy.Notify.wirdBody, time: Copy.Onboarding.notifyPreviewNow)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                if arrived > 0 {
                    banner(title: Copy.Prayer.name(.isha),
                           body: pages > 0 ? Copy.Notify.prayerWithPages(.isha, pages: pages) : Copy.Notify.prayer(.isha),
                           time: arrived > 1 ? (isha?.clock(model.timeZone).arabicDigits ?? "") : Copy.Onboarding.notifyPreviewNow)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, short ? 16 : 30)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, minHeight: short ? 270 : 320, maxHeight: 500)
        .background {
            GeometryReader { g in
                SkyPainting(moment: .still(.isha), size: g.size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous))
        .modifier(CardShadow())
        .task {
            guard arrived == 0 else { return }
            if reduceMotion { arrived = 2; return }
            for wait in [0.5, 1.3] {
                try? await Task.sleep(for: .seconds(wait))
                if Task.isCancelled { return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { arrived += 1 }
            }
        }
    }

    /// The lock screen's own way with the time: digits alone, no «م».
    private static func dial(_ date: Date, _ zone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute], from: date)
        let hour = ((c.hour ?? 0) + 11) % 12 + 1
        return String(format: "%d:%02d", hour, c.minute ?? 0).arabicDigits
    }

    /// iOS's own banner: the app's icon, its title and time on one line, the message under them, on
    /// light glass whatever the page's theme.
    private func banner(title: String, body: String, time: String) -> some View {
        HStack(spacing: 10) {
            Image("AppIconPreview").resizable().scaledToFill()
                .frame(width: 38, height: 38)
                .background(Palette.night)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)      // VoiceOver read the asset's name
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title).font(Typo.ui(15, .bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Text(time).font(Typo.small).opacity(0.72)
                }
                Text(body).font(Typo.ui(13.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(Palette.onAccent)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct PlusStep: View {
    @Environment(AppModel.self) private var model
    var done: () -> Void
    @State private var paywall = false

    var body: some View {
        StepScaffold(title: Copy.Onboarding.plusTitle,
                     primary: Copy.Onboarding.startFree, secondary: model.store.offersTrial ? Copy.Onboarding.tryPlus(model.store.trialLength) : Copy.Paywall.ctaBuy,
                     onPrimary: done, onSecondary: { paywall = true }) {
            VStack(alignment: .leading, spacing: 14) {
                // Free, said in one sentence; the choice here is between the two, not a feature table.
                VStack(alignment: .leading, spacing: 9) {
                    Badge(text: Copy.Onboarding.plusFreeHeader, tone: .plain)
                    Text(Copy.Onboarding.plusFreeLead).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(FeatureFlags.lock ? Copy.Onboarding.plusFreeLimitsWithLock : Copy.Onboarding.plusFreeLimits)
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .panel(padding: 14)
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Badge(text: Copy.Onboarding.plusPaidHeader, tone: .plus)
                        Spacer()
                        if let price = model.store.yearly?.displayPrice ?? (ScreenshotMode.screen != nil ? "٩٩ ر.س" : nil) {
                            Text(Copy.Paywall.yearlyDetail(price, trial: model.store.offersTrial ? model.store.trialLength : nil))
                                .font(Typo.captionBold).foregroundStyle(Palette.ink2)
                        } else {
                            Text(model.store.isLoading ? Copy.Paywall.loading : Copy.Paywall.storeUnavailable)
                                .font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    }
                    // Only what exists today: the lock is listed once it ships.
                    ForEach((FeatureFlags.lock ? [Copy.Paywall.benefitApps] : []) + [Copy.Paywall.benefitCircles, Copy.Paywall.benefitStats], id: \.self) { item in
                        HStack(alignment: .top, spacing: 10) {
                            ListCheck(kind: .chosen).padding(.top, 3)
                            Text(item).font(Typo.body).foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    // The trial's timeline is on the paywall, where the trial is taken.
                }
                .panel(padding: 14)
            }
        }
        .task { await model.store.load() }
        .sheet(isPresented: $paywall) { PaywallView(onFinish: { paywall = false; done() }).paperSheet() }
    }
}
