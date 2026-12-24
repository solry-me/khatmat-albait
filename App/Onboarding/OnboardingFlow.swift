import SwiftUI
import WirdCore

/// Setup: only what the app needs to start (who it's for, a goal, the city, the prayers to read
/// after), a first taste of reading, the reminders, then free vs Plus. Each step changes something
/// in the app. It was sixteen screens after Sukoon's flow; a quiz whose answers changed nothing,
/// phone hours the shipping app does nothing about, and the plan shown twice are gone (23 Dec 2026).
/// Invited relatives go straight to joining the house, then their own goal.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, you, who, name, location, plan, tryIt, notify, lock, plus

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

    /// The steps this person walks through. The name is for the family to see, so reading alone
    /// doesn't ask it (the house asks when one is made); an invited relative has just given it.
    private var path: [Step] {
        let steps: [Step]
        switch intent {
        case .me: steps = [.welcome, .you, .who, .location, .plan, .tryIt, .notify, .lock, .plus]
        case .family: steps = [.welcome, .you, .who, .name, .location, .plan, .tryIt, .notify, .lock, .plus]
        case .join: steps = [.welcome, .location, .plan, .notify, .lock, .plus]
        }
        // The lock step appears once the lock exists (FeatureFlags.lock). Whoever has Plus already, bought on the
        // phone before this one, isn't asked to buy it; the page they are on stays until it is answered.
        return steps.filter { ($0 != .lock || FeatureFlags.lock) && ($0 != .plus || step == .plus || !model.isPremium) }
    }

    var body: some View {
        let index = path.firstIndex(of: step) ?? 0
        // Membership is already confirmed: back never rejoins.
        let back: (() -> Void)? = index > 0 && !(intent == .join && step == .location) ? { go(path[index - 1]) } : nil
        ZStack {
            switch step {
            case .welcome:
                WelcomeStep(next: { intent = .me; go(.you) }, join: { joining = true })
            case .you: YouStep(next: { advance(from: .you) })
            case .who:
                WhoStep { family in
                    intent = family ? .family : .me
                    advance(from: .who)
                }
            case .name: NameStep(next: { advance(from: .name) })
            case .location: LocationStep(next: { advance(from: .location) })
            case .plan: PlanStep(choice: $choice, forFamily: intent != .me, next: { advance(from: .plan) })
            case .tryIt: TryItStep(next: { advance(from: .tryIt) })
            case .notify: NotifyStep(next: { advance(from: .notify) })
            case .lock: LockStep(next: { advance(from: .lock) })
            case .plus: PaywallView(inSetup: true) { finish() }
            }
        }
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
        .animation(.easeInOut(duration: 0.3), value: step)
        // The last step is light or dark as the hour is, whatever the theme: the clock over it follows, at Maghrib too.
        // (Once setup is done the tabs set the window's style themselves.)
        .onChange(of: plusIsDark) { _, dark in
            let style: UIUserInterfaceStyle = dark.map { $0 ? UIUserInterfaceStyle.dark : .light } ?? .unspecified
            for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                for window in scene.windows { window.overrideUserInterfaceStyle = style }
            }
        }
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

    /// The light of the page about Plus; nil on every other step.
    private var plusIsDark: Bool? { step == .plus ? model.skyPhase.isDark : nil }

    private func continueAfterJoin() {
        intent = .join
        go(.location)
    }

    private func go(_ next: Step) {
        // The page about Plus has the hour's light and the others the phone's. Where the two differ, the step being left
        // turned from white to black in one frame before it had faded.
        if (next == .plus) != (step == .plus), model.skyPhase.isDark != model.phoneIsDark {
            Dissolve.over { step = next }
        } else {
            withAnimation { step = next }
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
        Analytics.track(.onboardingDone, ["path": intent == .join ? "join" : (intent == .family ? "family" : "me")])
    }
}

enum GoalChoice: Hashable {
    case khatmahs(Int)
    case daily(Int)
}
