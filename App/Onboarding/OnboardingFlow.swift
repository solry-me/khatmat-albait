import SwiftUI
import WirdCore

/// Setup: only what the app needs to start (who it's for, a goal, the city, the prayers to read after), a first taste
/// of reading, the reminders, free vs Plus, and with Plus its lock. Each step changes something in the app. Invited relatives go straight
/// to joining the house, then their own goal.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, you, who, name, location, plan, tryIt, notify, plus, lock

        init?(screen: String) {
            if screen.hasPrefix("onboarding-who") { self = .who; return }      // "-girl", "-grandpa", "-none"
            if screen.hasPrefix("onboarding-you") { self = .you; return }
            if screen.hasPrefix("onboarding-name") { self = .name; return }
            if screen.hasPrefix("onboarding-plus") { self = .plus; return }     // "-t1000": at another hour
            let map: [String: Step] = [
                "onboarding-welcome": .welcome,
                "onboarding-location": .location, "onboarding-plan": .plan,
                "onboarding-try": .tryIt, "onboarding-notify": .notify, "onboarding-lock": .lock,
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
    /// Which way the pages go, and at which end the back button and the line come and go: said before they move (`go`).
    @State private var forward = true
    @State private var headerEdge = Edge.trailing
    /// The welcome has been left: coming back to it, it stands there whole.
    @State private var welcomed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The steps this person walks through. The name is for the family to see, so reading alone
    /// doesn't ask it (the house asks when one is made); an invited relative has just given it.
    private var path: [Step] {
        let steps: [Step]
        switch intent {
        case .me: steps = [.welcome, .you, .who, .location, .plan, .tryIt, .notify, .plus, .lock]
        case .family: steps = [.welcome, .you, .who, .name, .location, .plan, .tryIt, .notify, .plus, .lock]
        case .join: steps = [.welcome, .location, .plan, .notify, .plus, .lock]
        }
        // The lock is Plus's: its step comes for whoever has just got it, once there is a lock (FeatureFlags.lock).
        // Whoever has Plus already, bought on the phone before this one, isn't asked to buy it; the page they are on
        // stays until it is answered.
        return steps.filter { ($0 != .lock || FeatureFlags.lock && model.isPremium) && ($0 != .plus || step == .plus || !model.isPremium) }
    }

    var body: some View {
        let index = path.firstIndex(of: step) ?? 0
        // Membership is already confirmed: back never rejoins.
        let back: (() -> Void)? = index > 0 && !(intent == .join && step == .location) ? { go(path[index - 1]) } : nil
        ZStack(alignment: .top) {
            page(turn)
            if step != .welcome && step != .plus { header }
        }
        // The page itself never goes: between two steps the window's own white showed.
        .background { PlainPage(dark: plusIsDark) }
        .settlesFirst(step)
        .goesBack { back?() }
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
        // The last step is light or dark as the hour is, whatever the theme: the clock over it follows, at Maghrib too.
        // (Once setup is done the tabs set the window's style themselves.)
        // On the way in once the page stands there (it has its own light, and the step it pushes out has the phone's), on the
        // way out at once.
        .task(id: plusIsDark) {
            if plusIsDark != nil { try? await Task.sleep(for: .milliseconds(450)) }
            guard !Task.isCancelled else { return }
            WindowLight.turnWindows(plusIsDark.map { $0 ? UIUserInterfaceStyle.dark : .light } ?? .unspecified)
        }
        .onAppear {
            step = startStep
            if model.ramadanWindow == nil { choice = .daily(5) }
            if ScreenshotMode.still {
                intent = .family
                if ScreenshotMode.screen == "onboarding-join" { joining = true }
            } else if model.settings.pendingIntent == "joined" {
                continueAfterJoin()
            }
        }
    }

    /// The page before goes out as the next comes in, both whole, like sheets of paper pushed along: the next from the left,
    /// as an Arabic book is read, and back from the right. (One faded out before the other faded in, and at night every
    /// step was a flash of black.)
    private var turn: AnyTransition {
        reduceMotion ? .inTurn : .asymmetric(insertion: .move(edge: forward ? .trailing : .leading),
                                             removal: .move(edge: forward ? .leading : .trailing))
    }

    @ViewBuilder private func page(_ turn: AnyTransition) -> some View {
        switch step {
        case .welcome:
            WelcomeStep(settled: welcomed, next: { intent = .me; go(.you) }, join: { joining = true }).transition(turn)
        case .you: YouStep(face: model.myFace, next: { advance(from: .you) }).transition(turn)
        case .who:
            WhoStep { family in
                intent = family ? .family : .me
                advance(from: .who)
            }
            // Beside the step with a name to type: laid out as if the keyboard had already gone, or it came in while
            // still sliding down after it.
            .ignoresSafeArea(.keyboard)
            .transition(turn)
        case .name: NameStep(name: model.settings.displayName, next: { advance(from: .name) }).transition(turn)
        case .location: LocationStep(next: { advance(from: .location) }).ignoresSafeArea(.keyboard).transition(turn)
        case .plan: PlanStep(choice: $choice, next: { advance(from: .plan) }).transition(turn)
        case .tryIt: TryItStep(next: { advance(from: .tryIt) }).transition(turn)
        case .notify: NotifyStep(next: { advance(from: .notify) }).transition(turn)
        case .lock:
            #if LOCK
            LockStep(next: { advance(from: .lock) }).transition(turn)
            #else
            EmptyView()      // never on the way (`path`)
            #endif
        case .plus: PaywallView(inSetup: true) { advance(from: .plus) }.transition(turn)
        }
    }

    /// The back button and the line stay while the steps change under them, and go with the first step and the last, which
    /// have none or their own.
    private var header: some View {
        OnboardingHeader()
            .padding(.horizontal, Metrics.gutter)
            .frame(height: OnboardingHeader.room)
            // Drawn over the step, but read before it.
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(1)
            .transition(reduceMotion ? .inTurn : .move(edge: headerEdge))
    }

    /// The light of the page about Plus; nil on every other step.
    private var plusIsDark: Bool? { step == .plus ? model.skyPhase.isDark : nil }

    private func continueAfterJoin() {
        intent = .join
        go(.location)
    }

    private func go(_ next: Step) {
        forward = next.rawValue > step.rawValue
        headerEdge = next == .plus || step == .plus && !forward ? .leading : .trailing
        welcomed = true
        let from = step
        // Once the page on screen knows which way it goes.
        Task {
            guard step == from else { return }
            withAnimation(.smooth(duration: 0.42)) { step = next }
        }
    }

    /// On from a step, once. Two presses of «تفعيل التذكير» each waited for iOS's question and each moved on when it
    /// was answered, past the page about Plus and out of setup; two on a city passed over the pages after each prayer.
    private func advance(from answered: Step) {
        guard step == answered else { return }
        guard let i = path.firstIndex(of: step), i + 1 < path.count else { finish(); return }
        // The reading day can turn while setup is open: confirm a replacement before applying a plan that is
        // no longer there.
        if step.rawValue >= Step.plan.rawValue {
            model.tick()
            if step == .plan || goalDay != model.today {
                if case .khatmahs(let n) = choice, !model.ramadanKhatmahChoices.contains(n) {
                    choice = model.ramadanWindow != nil ? .khatmahs(1) : .daily(5)
                    go(.plan)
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
        model.state.startRecord(on: model.today)
        model.settings.onboardingDone = true
        model.noteOpened()
        Analytics.track(.onboardingDone, ["path": intent == .join ? "join" : (intent == .family ? "family" : "me")])
    }
}

enum GoalChoice: Hashable {
    case khatmahs(Int)
    case daily(Int)
}
