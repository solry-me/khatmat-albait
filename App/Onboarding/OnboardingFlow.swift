import FamilyControls
import SwiftUI
import WirdCore

/// Onboarding v2, after studying Sukoon's flow (design/research/sukoon-onboarding.md):
/// small yeses (who, name, hope, obstacles), personal maths (phone hours → what the time could be),
/// benefits that answer the obstacles, the plan, a first taste of the core loop (read Surat al-ʿAsr
/// and the door opens), permissions with honest priming, a plan that feels built for you, then
/// free vs Plus. Invited relatives take a short path straight to joining the house.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, who, name, hope, obstacles, phone, cost, changes, goal, plan, tryIt, location, notify, lock, ready, plus

        init?(screen: String) {
            let map: [String: Step] = [
                "onboarding-welcome": .welcome, "onboarding-who": .who, "onboarding-name": .name,
                "onboarding-hope": .hope, "onboarding-obstacles": .obstacles, "onboarding-phone": .phone,
                "onboarding-cost": .cost, "onboarding-changes": .changes, "onboarding-goal": .goal,
                "onboarding-plan": .plan, "onboarding-try": .tryIt, "onboarding-location": .location,
                "onboarding-notify": .notify, "onboarding-lock": .lock, "onboarding-ready": .ready, "onboarding-plus": .plus,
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
    @State private var answers = OnboardingAnswers()
    /// Whether iOS allowed the reminders, so the ready step only promises what was allowed.
    @State private var remindersOn = false

    /// The steps this person walks through. Invited relatives skip the questions and the demo.
    private var path: [Step] {
        let steps: [Step]
        switch intent {
        case .join: steps = [.welcome, .goal, .plan, .location, .notify, .lock, .ready, .plus]
        case .me, .family:
            // The phone hours and what they cost only for those who said the phone takes their
            // time: everyone else skipped past two screens about someone else (r29).
            steps = answers.obstacles.contains("phone") ? Step.allCases : Step.allCases.filter { $0 != .phone && $0 != .cost }
        }
        // The lock step appears once the lock exists (FeatureFlags.lock).
        return FeatureFlags.lock ? steps : steps.filter { $0 != .lock }
    }

    /// «نبني خطتك عليه»: the hope chooses the goal the next screens start from (still changeable).
    /// Finishing in Ramadan: one khatmah by its end. A steady wird: ten pages a day. Coming back
    /// after a break: a gentle five. Outside the weeks before Ramadan there are no khatmah options,
    /// so finishing in Ramadan starts from five pages a day.
    static func goal(for hope: String?, ramadan: Bool) -> GoalChoice {
        switch hope {
        case "steady": return .daily(10)
        case "return": return .daily(5)
        default: return ramadan ? .khatmahs(1) : .daily(5)
        }
    }

    var body: some View {
        let index = path.firstIndex(of: step) ?? 0
        // Membership is already confirmed. Back from the plan can edit the goal, never rejoin.
        let back: (() -> Void)? = index > 0 && !(intent == .join && step == .goal) ? { go(path[index - 1]) } : nil
        ZStack {
            switch step {
            case .welcome:
                WelcomeStep(next: { intent = .me; go(.who) }, join: { joining = true })
            case .who:
                WhoStep { family in
                    intent = family ? .family : .me
                    answers.forFamily = family
                    advance()
                }
            case .name: NameStep(next: advance)
            case .hope: HopeStep(hope: $answers.hope) { choice = Self.goal(for: answers.hope, ramadan: model.ramadanWindow != nil); advance() }
            case .obstacles: ObstaclesStep(selected: $answers.obstacles, next: advance)
            case .phone: PhoneStep(hours: $answers.phoneHours, next: advance)
            case .cost: CostStep(hours: answers.phoneHours, next: advance)
            case .changes: ChangesStep(answers: answers, next: advance)
            case .goal: GoalStep(choice: $choice, forFamily: intent != .me, next: advance)
            case .plan: PlanStep(choice: choice, next: advance)
            case .tryIt: TryItStep(next: advance)
            case .location: LocationStep(next: advance)
            case .notify: NotifyStep { allowed in remindersOn = allowed; advance() }
            case .lock: LockStep(next: advance)
            case .ready: ReadyStep(choice: choice, intent: intent, reminders: remindersOn, next: advance)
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
                // Believable answers for the screenshots.
                answers = OnboardingAnswers(forFamily: true, hope: "ramadan", obstacles: ["behind", "phone", "forget"], phoneHours: 4)
                intent = .family
                remindersOn = true
                if ScreenshotMode.screen == "onboarding-join" { joining = true }
            } else if model.settings.pendingIntent == "joined" {
                continueAfterJoin()
            }
        }
    }

    private func continueAfterJoin() {
        intent = .join
        answers.forFamily = true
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
            if step == .goal || goalDay != model.today {
                if case .khatmahs(let n) = choice, !model.ramadanKhatmahChoices.contains(n) {
                    choice = Self.goal(for: nil, ramadan: model.ramadanWindow != nil)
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
        model.settings.onboardingAnswers = answers
        switch intent {
        case .family: model.settings.pendingIntent = "family"
        case .join: break // Already joined. Open the house once without another form.
        case .me: model.settings.pendingIntent = nil
        }
        model.settings.onboardingDone = true
        // Coarse buckets only: no names, no free text.
        Analytics.track(.onboardingDone, [
            "path": intent == .join ? "join" : (intent == .family ? "family" : "me"),
            "hope": answers.hope ?? "none",
            "obstacles": answers.obstacles.sorted().joined(separator: ","),
            "phone": !answers.obstacles.contains("phone") ? "not-asked"
                : (answers.phoneHours <= 2 ? "0-2" : (answers.phoneHours <= 5 ? "3-5" : "6+")),
        ])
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

/// Back button and the app's progress bar (deep amber, then a gap and the remaining track), so the
/// whole length reads: the quiet well behind it was 1.13:1 on the page (r39 #10).
private struct OnboardingHeader: View {
    @Environment(\.onboardingNav) private var nav

    var body: some View {
        HStack(spacing: 14) {
            if let back = nav.back {
                BackTile(action: back)
            }
            ReadingProgressBar(fraction: Double(nav.index) / Double(max(1, nav.total)), fill: Palette.tabTint, height: 12)
                .environment(\.layoutDirection, .rightToLeft)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: nav.index)
            .accessibilityElement()
            .accessibilityLabel(Copy.Home.progress(nav.index, nav.total))
        }
        .frame(height: 53)
    }
}

/// Shared layout: header, an optional big sticker (gently floating), a centred title and subtitle,
/// content, and the buttons pinned at the bottom. A sticker only where it is the step's subject (the
/// mushaf for the goal, the bell for reminders); a step whose content is already the picture, or
/// whose title says it all, has none.
private struct StepScaffold<Content: View>: View {
    var art: String?
    let title: String
    var subtitle: String?
    var primary: String?
    var primaryDisabled = false
    var secondary: String?
    var onPrimary: () -> Void = {}
    var onSecondary: (() -> Void)?
    /// The title and content sit in the middle of the space above the button, not at its top: a
    /// short step left half the screen empty under its last line (owner, 20 Dec 2026).
    var centered = false
    /// What the faded main action waits for, in full ink above it: inside the faded button it
    /// measured 2.8:1 (r39 #7).
    var waiting: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            OnboardingHeader().padding(.top, 8)
            GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    if let art {
                        FloatingSticker(name: art, size: 104)
                            .padding(.top, 22)
                    }
                    Text(title).font(Typo.display(30)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, art == nil ? 40 : 18)
                    if let subtitle {
                        Text(subtitle).font(Typo.ui(16, .medium)).foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)
                            .padding(.horizontal, 8)
                    }
                    content
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 26)
                }
                .padding(.bottom, 22)
                .frame(minHeight: centered ? geo.size.height : 0)
            }
            .scrollIndicators(.hidden)
            }
            // Long steps melt into the footer instead of being cut by it.
            .mask(VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 22)
            })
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
        .skyBackdrop(dayFrame: .asr)
        .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.1)) { appear = true } }
    }
}

private struct WhoStep: View {
    var pick: (Bool) -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.whoTitle, subtitle: Copy.Onboarding.whoSubtitle) {
            VStack(spacing: 16) {
                card(icon: "icon-mushaf", fallback: "book.closed.fill", title: Copy.Onboarding.whoMe,
                     line: Copy.Onboarding.whoMeLine, body: Copy.Onboarding.whoMeBody, family: false) { pick(false) }
                card(icon: "icon-house", fallback: "house.fill", title: Copy.Onboarding.whoFamily,
                     line: Copy.Onboarding.whoFamilyLine, body: Copy.Onboarding.whoFamilyBody, family: true) { pick(true) }
            }
        }
    }

    private func card(icon: String, fallback: String, title: String, line: String, body: String, family: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                let art = StickerIcon(name: icon, fallback: fallback, size: 56)
                let heading = Text(title).font(Typo.display(23)).foregroundStyle(Palette.ink)
                let detail = Text(line).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) {
                        art
                        VStack(alignment: .leading, spacing: 2) {
                            heading
                            detail
                        }
                        .fixedSize()
                        Spacer(minLength: 4)
                        if family {
                            HStack(spacing: -11) {
                                ForEach([AvatarKind.baba, .mama, .son, .daughter]) { k in
                                    Avatar(name: k.label, colorIndex: 0, kind: k, size: 30, ring: Palette.card)
                                }
                            }
                            .fixedSize()
                        }
                        Chevron()
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 14) {
                            art
                            heading
                            Spacer(minLength: 0)
                            Chevron()
                        }
                        detail
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Text(body).font(Typo.ui(15)).foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .panel(padding: 18)       // a route to choose: flat (only the main button is raised)
        }
        .buttonStyle(FlatPressStyle())
    }
}

private struct NameStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var name = ""
    @State private var avatar: AvatarKind = .son
    @FocusState private var focused: Bool

    var body: some View {
        StepScaffold(title: Copy.Onboarding.nameTitle, subtitle: Copy.Onboarding.nameSubtitle,
                     primary: Copy.Common.next, primaryDisabled: name.trimmingCharacters(in: .whitespaces).isEmpty,
                     secondary: Copy.Common.skip,
                     onPrimary: save, onSecondary: next) {
            VStack(alignment: .leading, spacing: 18) {
                // One box, as in the family forms (it used to sit inside a second outlined card).
                TextField(text: $name, prompt: Text(Copy.Onboarding.namePlaceholder).foregroundStyle(Palette.placeholder)) {
                    Text(Copy.Onboarding.nameTitle)
                }
                    .font(Typo.display(22, bold: false))
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit { if !name.isEmpty { save() } }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 60)
                    .frosted(radius: 18)
                Text(Copy.Onboarding.avatarLabel).font(Typo.captionBold).foregroundStyle(Palette.inkSoft)
                AvatarPicker(selection: $avatar)
                // Privacy is the raised hand, as on the reminders step: in this app a padlock is the lock.
                Label(Copy.Onboarding.namePrivacy, systemImage: "hand.raised.fill")
                    .font(Typo.small).foregroundStyle(Palette.inkSoft)
            }
        }
        .onAppear {
            name = model.settings.displayName
            avatar = AvatarKind(rawValue: model.settings.avatar ?? "") ?? .son
            if ScreenshotMode.screen == nil { focused = name.isEmpty }
        }
    }

    private func save() {
        model.settings.displayName = name.trimmingCharacters(in: .whitespaces)
        model.settings.avatar = avatar.rawValue
        next()
    }
}

private struct HopeStep: View {
    @Binding var hope: String?
    var next: () -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.hopeTitle, subtitle: Copy.Onboarding.hopeSubtitle,
                     primary: Copy.Common.next, primaryDisabled: hope == nil, onPrimary: next) {
            VStack(spacing: 10) {
                // Words only: the answer is the text, and no picture says it better.
                ForEach(Copy.Onboarding.hopes.indices, id: \.self) { i in
                    let h = Copy.Onboarding.hopes[i]
                    OptionCard(title: h.title, selected: hope == h.id) { hope = h.id }
                }
            }
        }
    }
}

private struct ObstaclesStep: View {
    @Binding var selected: [String]
    var next: () -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.obstaclesTitle, subtitle: Copy.Onboarding.obstaclesSubtitle,
                     primary: selected.isEmpty ? Copy.Common.next : Copy.Onboarding.thatsMe, onPrimary: next) {
            VStack(spacing: 10) {
                ForEach(Copy.Onboarding.obstacles.indices, id: \.self) { i in
                    let o = Copy.Onboarding.obstacles[i]
                    OptionCard(title: o.title, selected: selected.contains(o.id), multi: true) {
                        if let at = selected.firstIndex(of: o.id) { selected.remove(at: at) } else { selected.append(o.id) }
                    }
                }
            }
        }
    }
}

private struct PhoneStep: View {
    @Binding var hours: Int

    var next: () -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.phoneTitle, subtitle: Copy.Onboarding.phoneSubtitle,
                     primary: Copy.Common.next, onPrimary: next) {
            VStack(spacing: 18) {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text(hours.ar).font(Typo.display(72)).foregroundStyle(Palette.ink)
                        .contentTransition(.numericText())
                    Text(Copy.Onboarding.phoneHoursUnit(hours))
                        .font(Typo.display(20, bold: false)).foregroundStyle(Palette.ink2)
                }
                .frame(maxWidth: .infinity)
                Slider(value: Binding(get: { Double(hours) }, set: { hours = Int($0.rounded()) }), in: 1...10, step: 1)
                    // Deep amber: saffron on the white card was 2.0:1 (r39 #10).
                    .tint(Palette.tabTint)
                    // Without these VoiceOver said only "adjustable, 4".
                    .accessibilityLabel(Copy.Onboarding.phoneTitle)
                    .accessibilityValue(Copy.Common.hours(hours))
                Text(Copy.Onboarding.phoneReaction(hours))
                    .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .sticker(padding: 20, radius: Metrics.heroRadius, lift: 4)
            .animation(.spring(response: 0.3), value: hours)
            .sensoryFeedback(.selection, trigger: hours)
        }
    }
}

private struct CostStep: View {
    @Environment(AppModel.self) private var model
    let hours: Int
    var next: () -> Void

    /// About 2 minutes a page: 604 pages ≈ 1208 minutes.
    private var khatmDays: Int { max(1, Int((1208.0 / (Double(hours) * 60)).rounded())) }
    private var ramadanPages: Int {
        guard let w = model.ramadanWindow else { return 20 }
        return WirdPlanner.pagesPerDay(khatmahs: 1, days: w.end.days(since: w.start) + 1)
    }

    var body: some View {
        let minutes = ramadanPages * 2
        StepScaffold(title: Copy.Onboarding.costTitle, subtitle: Copy.Onboarding.costSubtitle,
                     primary: Copy.Onboarding.showMeHow, onPrimary: next) {
            VStack(alignment: .leading, spacing: 12) {
                stat("icon-phone", "iphone", Copy.Common.hours(hours * 7), Copy.Onboarding.costWeek)
                stat("icon-mushaf", "book.closed.fill", nil, Copy.Onboarding.costKhatm(khatmDays))
                // A display like the three above it: saffron is for what you press, so the soft
                // saffron box it sat in claimed a meaning it hasn't.
                Text(Copy.Onboarding.costRamadan(minutes, hours: hours))
                    .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .panel(padding: 14)
                    .padding(.top, 4)
                Text(Copy.Onboarding.costHope).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                HStack {
                    Text(Copy.Onboarding.costNote).font(Typo.small).foregroundStyle(Palette.inkSoft)
                    Spacer()
                    ShareLink(item: Copy.Onboarding.costShareText(hours, khatmDays)) {
                        Label(Copy.Onboarding.costShare, systemImage: "square.and.arrow.up")
                            .font(Typo.captionBold).foregroundStyle(Palette.ink)
                            .frame(minHeight: 44)       // Apple's minimum touch target
                            .contentShape(Rectangle())
                    }
                }
            }
        }
    }

    private func stat(_ sticker: String, _ symbol: String, _ big: String?, _ label: String) -> some View {
        HStack(spacing: 14) {
            StickerIcon(name: sticker, fallback: symbol, size: 50)
            if let big {
                Text(big).font(Typo.display(26)).foregroundStyle(Palette.ink)
                Text(label).font(Typo.bodyBold).foregroundStyle(Palette.ink2)
            } else {
                Text(label).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .panel(padding: 14)          // a display: flat, so it never reads as a button
    }
}

private struct ChangesStep: View {
    @Environment(AppModel.self) private var model
    let answers: OnboardingAnswers
    var next: () -> Void

    private var picks: [String] {
        var ids = answers.obstacles.isEmpty ? ["fade", "behind", "unsure"] : answers.obstacles
        if answers.forFamily { ids.append("family") }
        return Array(ids.prefix(4))
    }

    var body: some View {
        StepScaffold(title: Copy.Onboarding.changesTitle(model.settings.displayName),
                     subtitle: Copy.Onboarding.changesSubtitle, primary: Copy.Common.next, onPrimary: next) {
            VStack(spacing: 12) {
                ForEach(picks, id: \.self) { id in
                    if let b = id == "phone" && FeatureFlags.lock ? Copy.Onboarding.phoneBenefitWithLock : Copy.Onboarding.benefits[id] {
                        HStack(alignment: .top, spacing: 14) {
                            IconTile(symbol: b.icon, size: 44)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(b.title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                Text(b.body).font(Typo.caption).foregroundStyle(Palette.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .panel(padding: 14)
                    }
                }
            }
        }
    }
}

private struct GoalStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var choice: GoalChoice
    /// Family or invited: say this is one's own reading, apart from the house's shared khatmah.
    var forFamily = false
    var next: () -> Void

    var body: some View {
        let showBothGoals = typeSize.isAccessibilitySize && model.ramadanWindow != nil
        ScrollViewReader { proxy in
            StepScaffold(title: showBothGoals ? Copy.Onboarding.goalRamadanTitle : Copy.Onboarding.goalTitle,
                         subtitle: forFamily ? Copy.Onboarding.goalSubtitleFamily : Copy.Onboarding.goalSubtitle,
                         primary: Copy.Common.next, onPrimary: next) {
                VStack(spacing: 10) {
                    if let window = model.ramadanWindow {
                        let days = window.end.days(since: window.start) + 1
                        ForEach(model.ramadanKhatmahChoices, id: \.self) { n in
                            option(title: Copy.Onboarding.khatmahsBy(n),
                                   detail: Copy.Onboarding.planLine(WirdPlanner.pagesPerDay(khatmahs: n, days: days)),
                                   selected: choice == .khatmahs(n)) { choice = .khatmahs(n) }
                        }
                    }
                    dailyOption.id("daily")
                }
            }
            .onChange(of: choice, initial: true) { _, selected in
                switch selected {
                case .khatmahs(let n): proxy.scrollTo(n)
                // Include the amounts and keep the bottom row above the footer fade.
                case .daily: proxy.scrollTo("daily", anchor: .center)
                }
            }
        }
    }

    private var dailyOption: some View {
        let selectedPages: Int? = { if case .daily(let p) = choice { return p } else { return nil } }()
        return VStack(alignment: .leading, spacing: 12) {
            option(title: Copy.Onboarding.goalDaily, detail: Copy.Onboarding.goalDailyHint, selected: selectedPages != nil) {
                choice = .daily(selectedPages ?? 5)
            }
            if selectedPages != nil {
                VStack(spacing: 8) {
                    if typeSize.isAccessibilitySize {
                        amounts([2, 5])
                        amounts([10, 20])
                    } else {
                        amounts([2, 5, 10, 20])
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: selectedPages)
    }

    private func amounts(_ pages: [Int]) -> some View {
        HStack(spacing: 8) {
            ForEach(pages, id: \.self) { p in
                Button { choice = .daily(p) } label: {
                    Text(Copy.Common.pages(p)).font(Typo.captionBold)
                }
                .buttonStyle(ChoiceChipStyle(on: choice == .daily(p), height: 40))
            }
        }
    }

    private func option(title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        OptionCard(title: title, detail: detail, selected: selected, action: action)
    }
}

/// «متى تقرأ؟»: tap the sky tiles to choose the prayers you read after; the pages re-split live.
private struct PlanStep: View {
    @Environment(AppModel.self) private var model
    let choice: GoalChoice
    var next: () -> Void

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
        let slots = model.settings.readingSlots
        let split = WirdPlanner.prayerSplit(pages, over: slots)
        // One title; the day's pages are the card's own line, over the five prayers they're spread on;
        // everything centred like the title, in the middle of the screen (owner, 20 Dec 2026: two big
        // headings, mixed alignment and an empty lower half made a "horrible" layout).
        StepScaffold(title: Copy.Onboarding.planWhenTitle, subtitle: Copy.Onboarding.planWhenSubtitle,
                     primary: Copy.Common.ok, onPrimary: next, centered: true) {
            VStack(spacing: 18) {
            VStack(spacing: 18) {
                // Before Ramadan the line says when these pages apply, as the ready step does: a bare
                // «٢١ صفحة يوميًا» read as starting today, and the warm-up line under it contradicted it.
                Text(beforeRamadan ? Copy.Onboarding.planLineRamadan(pages) : Copy.Onboarding.planLine(pages))
                    .font(Typo.display(22)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
                PrayerChoices { i, slot, asRow in
                    let on = slots.contains(slot)
                    Button { toggle(slot) } label: {
                        if asRow {
                            PrayerAllocationRow(slot: slot, title: Copy.Prayer.name(slot), pages: split[i],
                                                lit: on, titleColor: on ? Palette.ink : Palette.inkSoft)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        } else {
                            VStack(spacing: 5) {
                                PrayerSky(slot: slot, side: 52)
                                    .saturation(on ? 1 : 0.1)
                                    .opacity(on ? 1 : 0.55)
                                    .glassRim(radius: 15)
                                // Straight on the wash, so softened ink: ink 2 measured 3.6:1 under the
                                // skies and ink 3 less. The faded sky says a prayer is off.
                                // One line each, shrinking to the column at large text sizes, where
                                // the five page counts ran together (r63).
                                Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, .bold)).foregroundStyle(on ? Palette.ink : Palette.inkSoft)
                                    .lineLimit(1).minimumScaleFactor(0.5)
                                    .padding(.horizontal, 3)
                                Text(on && split[i] > 0 ? Copy.Common.pages(split[i]) : " ")
                                    .font(Typo.ui(12, .medium)).foregroundStyle(Palette.inkSoft)
                                    .lineLimit(1).minimumScaleFactor(0.5)
                                    .padding(.horizontal, 3)
                                    .contentTransition(.numericText())
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
                .sensoryFeedback(.selection, trigger: slots)
                .animation(.spring(response: 0.3), value: slots)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20).padding(.horizontal, 10)
            .frosted(radius: Metrics.cardRadius)
                // Facts are plain lines (NoteLine), in softened ink on the wash, centred like the rest.
                if beforeRamadan {
                    NoteLine(text: Copy.Onboarding.planRamadanNote, size: 14, align: .center, color: Palette.inkSoft)
                }
                NoteLine(text: Copy.Onboarding.planReassure, size: 14, align: .center, color: Palette.inkSoft)
            }
        }
    }

    private func toggle(_ slot: PrayerSlot) {
        var s = model.settings.readingSlots
        if s.contains(slot) {
            guard s.count > 1 else { return }   // at least one prayer
            s.remove(slot)
        } else {
            s.insert(slot)
        }
        model.settings.readingPrayers = s.count == PrayerSlot.obligatory.count ? nil : s
    }
}

/// Surat al-ʿAsr, one ayah per card (Tanzil text, verbatim). As in the reader, tapping moves
/// focus; swiping the current verse marks it read. When all three are read, the door opens.
private struct TryItStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var read: Set<Int> = []
    @State private var focus = 1
    @State private var doorOpen = false
    @Environment(\.colorScheme) private var scheme

    private let sura = 103

    var body: some View {
        let quran = model.quran
        let count = quran.sura(sura).ayas
        let done = read.count == count
        StepScaffold(title: Copy.Onboarding.tryTitle, subtitle: done ? Copy.Onboarding.tryDone : Copy.Onboarding.trySubtitle,
                     primary: Copy.Common.next, primaryDisabled: !done,
                     // Never a compulsory puzzle: the tutorial can be passed over.
                     secondary: done ? nil : Copy.Common.skip, onPrimary: next, onSecondary: done ? nil : next,
                     waiting: Copy.Onboarding.tryWait) {
            VStack(spacing: 12) {
                if let basmala = quran.displayParts(VerseRef(sura, 1)).basmala {
                    Text(basmala).font(Typo.quran(24)).foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity)
                }
                ForEach(1...count, id: \.self) { aya in
                    if !read.contains(aya) {
                        DemoVerseCard(number: aya, text: quran.displayParts(VerseRef(sura, aya)).body,
                                      current: focus == aya, hint: read.isEmpty, tap: { focus = aya }) {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.35)) {
                                _ = read.insert(aya)
                                focus = (1...count).first { !read.contains($0) } ?? count
                            }
                        }
                    }
                }
                if done {
                    // The reward, after the reading: Home's house (Asr, for Surat al-Asr; Isha at
                    // night), and its door swings open, as Home's will when a day's reading is done.
                    // A framed picture on the plain page, as the family's house card shows it.
                    GeometryReader { g in
                        SkyPainting(moment: .still(scheme == .dark ? .isha : .asr), size: g.size, doorOpen: doorOpen)
                            .frame(width: g.size.width, height: g.size.height)
                    }
                    .aspectRatio(1 / 0.62, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
                    .modifier(CardShadow())
                    .padding(.top, 6)
                    .transition(.opacity)
                    .accessibilityHidden(true)
                    .onAppear { withAnimation(.easeInOut(duration: 1.2).delay(0.5)) { doorOpen = true } }
                    Label(Copy.Reader.suraDone, systemImage: "checkmark.seal.fill")
                        .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                }
            }
            .sensoryFeedback(.success, trigger: done)
        }
    }
}

/// The same verse face and focus behaviour as the reader. Native swipeActions require a List;
/// onboarding scrolls in StepScaffold, so a horizontal drag supplies the same read action here.
private struct DemoVerseCard: View {
    let number: Int
    let text: String
    let current: Bool
    /// Show the gesture (until the first verse is marked read).
    let hint: Bool
    let tap: () -> Void
    let markRead: () -> Void
    @State private var drag: CGFloat = 0
    /// Once someone has dragged a card, the cards stop showing the gesture.
    @State private var touched = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VerseCard(number: number, text: text, current: current, night: scheme == .dark,
                  // Pressing «قرأتُها» stops the nudge too, so the button stops sliding (r40 #4).
                  fontSize: 25, select: tap, markRead: current ? { touched = true; markRead() } : nil)
            .offset(x: drag)
            .simultaneousGesture(DragGesture(minimumDistance: 20)
                .onChanged { value in
                    guard current, abs(value.translation.width) > abs(value.translation.height) else { return }
                    touched = true
                    drag = value.translation.width
                }
                .onEnded { value in
                    if current, abs(value.translation.width) >= 70,
                       abs(value.translation.width) > abs(value.translation.height) {
                        markRead()
                    }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { drag = 0 }
                })
            // The verse to read shows the gesture: it slides a little and springs back, now and
            // then, until it is dragged (the subtitle says it in words too).
            .task(id: current && hint && !reduceMotion) {
                guard current, hint, !reduceMotion, ScreenshotMode.screen == nil else {
                    drag = 0
                    return
                }
                try? await Task.sleep(for: .seconds(1.2))
                while !Task.isCancelled && !touched {
                    withAnimation(.easeInOut(duration: 0.35)) { drag = -36 }
                    try? await Task.sleep(for: .seconds(0.4))
                    if touched || Task.isCancelled { break }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { drag = 0 }
                    try? await Task.sleep(for: .seconds(3.5))
                }
            }
    }
}

private struct LocationStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var picking = false
    @State private var locator = LocationService()

    var body: some View {
        StepScaffold(title: Copy.Onboarding.locationTitle, subtitle: Copy.Onboarding.locationBody,
                     primary: Copy.Onboarding.useMyLocation, primaryDisabled: locator.locating,
                     secondary: Copy.Onboarding.pickCity,
                     onPrimary: {
                         locator.locate { fix in
                             guard let fix else { picking = true; return }
                             model.settings.location = fix
                             next()
                         }
                     },
                     onSecondary: { locator.cancel(); picking = true }) {
            VStack(spacing: 12) {
                if let times = model.prayerTimes {
                    PrayerChoices(columnSpacing: 8) { _, slot, asRows in
                        let name = Text(Copy.Prayer.name(slot)).font(Typo.captionBold).foregroundStyle(Palette.ink)
                        let time = Text(times.time(slot).map { $0.clock(model.timeZone).arabicDigits } ?? "")
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                        if asRows {
                            ViewThatFits(in: .horizontal) {
                                HStack {
                                    name.fixedSize()
                                    Spacer(minLength: 8)
                                    time.fixedSize()
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    name
                                    time
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .accessibilityElement(children: .combine)
                        } else {
                            VStack(spacing: 4) {
                                name
                                time
                            }
                        }
                    }
                    .panel(padding: 12)
                    Text(model.settings.effectiveLocation.cityName ?? "")
                        .font(Typo.caption).foregroundStyle(Palette.inkSoft)
                }
                if locator.locating { ProgressView() }
            }
        }
        .onDisappear { locator.cancel() }
        .sheet(isPresented: $picking) {
            CityPicker(current: model.settings.location?.cityName) { city in
                locator.cancel()
                model.settings.location = city.location
                picking = false
                next()
            }
            .paperSheet()
        }
    }
}

struct CityPicker: View {
    /// The city chosen now, if any: it carries the chosen tick.
    var current: String? = nil
    var pick: (Cities.City) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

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
    /// Carries whether iOS allowed the reminders.
    var next: (Bool) -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.notifyTitle, subtitle: Copy.Onboarding.notifyBody,
                     primary: Copy.Onboarding.notifyAllow, secondary: Copy.Common.later,
                     onPrimary: {
                         Task {
                             await model.updateNotificationPermission(request: true)
                             model.settings.prayerReminders = true
                             model.settings.readingEnabled = true
                             next(model.remindersAllowed)
                         }
                     },
                     onSecondary: {
                         model.settings.prayerReminders = false
                         model.settings.readingEnabled = false
                         next(false)
                     }) {
            VStack(spacing: 10) {
                let i = model.prayerSplit.firstIndex { $0 > 0 } ?? 2
                let slot = PrayerSlot.obligatory[i]
                // With no pages due the preview is the plain prayer line, never «بعدها ٠ صفحة».
                let pages = model.prayerSplit[i]
                notificationPreview(title: Copy.Prayer.name(slot),
                                    body: pages > 0 ? Copy.Notify.prayerWithPages(slot, pages: pages) : Copy.Notify.prayer(slot),
                                    time: Copy.Onboarding.notifyPreviewNow)
                // Set back a little by size only: a fade took its small print to 3.4:1 (r39 #8).
                notificationPreview(title: Copy.Notify.wirdTitle, body: Copy.Notify.wirdBody, time: Copy.Onboarding.notifyPreviewEvening)
                    .scaleEffect(0.96)
                Label(Copy.Onboarding.notifyNoAds, systemImage: "hand.raised.fill")
                    .font(Typo.captionBold).foregroundStyle(Palette.ink)
                    .padding(.top, 6)
            }
        }
    }

    private func notificationPreview(title: String, body: String, time: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image("AppIconPreview").resizable().scaledToFill()
                .frame(width: 38, height: 38)
                .background(Palette.night)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)      // VoiceOver read the asset's name
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Spacer()
                    Text(time).font(Typo.small).foregroundStyle(Palette.ink2)
                }
                Text(body).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
        .panel(padding: 14)
    }
}

/// «نجهّز خطتك…» then «خطة عبدالله جاهزة»: the house windows light one by one while each part of
/// the plan is ticked off, then the plan itself with today's real times.
private struct ReadyStep: View {
    @Environment(AppModel.self) private var model
    let choice: GoalChoice
    let intent: OnboardingFlow.Intent
    /// The reminders were allowed on the step before.
    let reminders: Bool
    var next: () -> Void
    @State private var ticked = 0
    @State private var built = ScreenshotMode.screen == "onboarding-ready"

    private var pages: Int {
        switch choice {
        case .daily(let p): return p
        case .khatmahs(let n):
            guard let w = model.ramadanWindow else { return 5 }
            return WirdPlanner.target(for: .khatmah(count: n, start: w.start, end: w.end),
                                      on: w.start, pagesReadBefore: 0)
        }
    }

    /// Only what is true: the reminders once iOS allowed them. No «house ready» tick: the house is
    /// made later, on the family tab (r36).
    private var checklist: [String] {
        var items = [Copy.Onboarding.buildingPrayerTimes(model.settings.effectiveLocation.cityName ?? ""),
                     Copy.Onboarding.buildingSplit(pages)]
        if reminders { items.append(Copy.Onboarding.buildingReminders) }
        return items
    }

    var body: some View {
        let name = model.settings.displayName
        if built {
            ready(name: name)
        } else {
            VStack(spacing: 22) {
                Spacer()
                Text(Copy.Onboarding.building(name)).font(Typo.display(24)).foregroundStyle(Palette.ink)
                VStack(alignment: .leading, spacing: 10) {
                    // Each part gets iOS's bare check as it's ready, never a tick in a circle
                    // (owner, 17 Dec 2026); the part still to come waits in faint ink.
                    ForEach(Array(checklist.enumerated()), id: \.offset) { i, item in
                        HStack(spacing: 10) {
                            ListCheck(kind: .done).opacity(i < ticked ? 1 : 0)
                            Text(item).font(Typo.bodyBold)
                                .foregroundStyle(i < ticked ? Palette.ink : Palette.ink3)
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .plainPage()
            .task {
                for i in 1...checklist.count {
                    try? await Task.sleep(for: .milliseconds(650))
                    withAnimation(.spring(response: 0.35)) { ticked = i }
                }
                try? await Task.sleep(for: .milliseconds(500))
                withAnimation(.easeInOut(duration: 0.4)) { built = true }
            }
            .sensoryFeedback(.selection, trigger: ticked)
        }
    }

    private func ready(name: String) -> some View {
        let split = WirdPlanner.prayerSplit(pages, over: model.settings.readingSlots)
        // A khatmah plan made before Ramadan: what happens now comes first, then Ramadan's pages.
        let daysToRamadan: Int? = {
            guard case .khatmahs = choice, let w = model.ramadanWindow, model.today < w.start else { return nil }
            return w.start.days(since: model.today)
        }()
        // The list is Ramadan's plan, so before Ramadan its times are the first Ramadan day's.
        let times = daysToRamadan != nil ? model.ramadanWindow.flatMap { model.prayerTimes(on: $0.start) } : model.prayerTimes
        return StepScaffold(title: Copy.Onboarding.readyTitle(name), subtitle: Copy.Onboarding.readySubtitle,
                            primary: Copy.Onboarding.readyGo, onPrimary: next) {
            VStack(alignment: .leading, spacing: 14) {
                // A fact, so a plain line: dashed means a note still to do.
                if let daysToRamadan {
                    NoteLine(text: Copy.Onboarding.readyRamadan(daysToRamadan), size: 14, align: .leading, color: Palette.inkSoft)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(daysToRamadan == nil ? Copy.Onboarding.planLine(pages) : Copy.Onboarding.planLineRamadan(pages))
                        .font(Typo.display(daysToRamadan == nil ? 30 : 26)).foregroundStyle(Palette.ink)
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        if split[i] > 0 {
                            PrayerAllocationRow(slot: slot, title: Copy.Home.afterPrayer(Copy.Prayer.name(slot)),
                                                pages: split[i], time: times?.time(slot)?.clock(model.timeZone).arabicDigits)
                        }
                    }
                }
                .panel(padding: 16)
                if intent == .family {
                    NoteLine(text: Copy.Onboarding.readyFamily, size: 14, align: .leading, color: Palette.inkSoft)
                } else if intent == .join {
                    NoteLine(text: Copy.Onboarding.readyJoin, size: 14, align: .leading, color: Palette.inkSoft)
                }
            }
        }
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
