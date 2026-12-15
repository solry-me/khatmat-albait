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
    @State private var step: Step = .welcome
    @State private var choice: GoalChoice = .khatmahs(1)
    @State private var intent: Intent = .me
    @State private var answers = OnboardingAnswers()

    /// The steps this person walks through. Invited relatives skip the questions and the demo.
    private var path: [Step] {
        let steps: [Step]
        switch intent {
        case .join: steps = [.welcome, .name, .goal, .plan, .location, .notify, .lock, .ready, .plus]
        case .me, .family: steps = Step.allCases
        }
        // The lock step appears once the lock exists (FeatureFlags.lock).
        return FeatureFlags.lock ? steps : steps.filter { $0 != .lock }
    }

    var body: some View {
        let index = path.firstIndex(of: step) ?? 0
        let back: (() -> Void)? = index > 0 ? { go(path[index - 1]) } : nil
        ZStack {
            switch step {
            case .welcome:
                WelcomeStep(next: { intent = .me; go(.who) }, join: { intent = .join; answers.forFamily = true; go(.name) })
            case .who:
                WhoStep { family in
                    intent = family ? .family : .me
                    answers.forFamily = family
                    advance()
                }
            case .name: NameStep(next: advance)
            case .hope: HopeStep(hope: $answers.hope, next: advance)
            case .obstacles: ObstaclesStep(selected: $answers.obstacles, next: advance)
            case .phone: PhoneStep(hours: $answers.phoneHours, next: advance)
            case .cost: CostStep(hours: answers.phoneHours, next: advance)
            case .changes: ChangesStep(answers: answers, next: advance)
            case .goal: GoalStep(choice: $choice, forFamily: intent != .me) { applyGoal(); advance() }
            case .plan: PlanStep(choice: choice, next: advance)
            case .tryIt: TryItStep(next: advance)
            case .location: LocationStep(next: advance)
            case .notify: NotifyStep(next: advance)
            case .lock: LockStep(next: advance)
            case .ready: ReadyStep(choice: choice, intent: intent, next: advance)
            case .plus: PlusStep { finish() }
            }
        }
        .environment(\.onboardingNav, OnboardingNav(index: index, total: path.count - 1, back: back))
        .animation(.easeInOut(duration: 0.3), value: step)
        .onAppear {
            step = startStep
            if model.ramadanWindow == nil { choice = .daily(5) }
            if ScreenshotMode.screen != nil {
                // Believable answers for the screenshots.
                answers = OnboardingAnswers(forFamily: true, hope: "ramadan", obstacles: ["behind", "phone", "forget"], phoneHours: 4)
                intent = .family
            }
        }
    }

    private func go(_ next: Step) {
        withAnimation { step = next }
    }

    private func advance() {
        guard let i = path.firstIndex(of: step), i + 1 < path.count else { finish(); return }
        go(path[i + 1])
    }

    private func applyGoal() {
        switch choice {
        case .daily(let pages):
            model.setGoal(.daily(pages: pages))
            model.settings.scheduledGoal = nil
        case .khatmahs(let n):
            guard let window = model.ramadanWindow else { model.setGoal(.daily(pages: 5)); return }
            let goal = WirdGoal.khatmah(count: n, start: window.start, end: window.end)
            if model.today >= window.start {
                model.setGoal(goal)
            } else {
                // Warm-up until 1 Ramadan, then the khatmah plan takes over by itself.
                model.setGoal(.daily(pages: 5))
                model.settings.scheduledGoal = goal
            }
        }
    }

    private func finish() {
        model.settings.onboardingAnswers = answers
        switch intent {
        case .family: model.settings.pendingIntent = "family"
        case .join: model.settings.pendingIntent = "join"
        case .me: model.settings.pendingIntent = nil
        }
        model.settings.onboardingDone = true
        // Coarse buckets only: no names, no free text.
        Analytics.track(.onboardingDone, [
            "path": intent == .join ? "join" : (intent == .family ? "family" : "me"),
            "hope": answers.hope ?? "none",
            "obstacles": answers.obstacles.sorted().joined(separator: ","),
            "phone": answers.phoneHours <= 2 ? "0-2" : (answers.phoneHours <= 5 ? "3-5" : "6+"),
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

/// Back button and a clean progress bar (marigold fill in an outlined track).
private struct OnboardingHeader: View {
    @Environment(\.onboardingNav) private var nav

    var body: some View {
        HStack(spacing: 14) {
            if let back = nav.back {
                BackTile(action: back)
            }
            GeometryReader { g in
                let f = CGFloat(nav.index) / CGFloat(max(1, nav.total))
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.card)
                    Capsule().fill(Palette.saffron)
                        .frame(width: max(14, g.size.width * f))
                        .overlay(alignment: .trailing) {
                            Circle().fill(Palette.raised).frame(width: 6, height: 6).padding(.trailing, 4)
                        }
                }
                .overlay(Capsule().stroke(Palette.edge, lineWidth: 2))
                .environment(\.layoutDirection, .rightToLeft)
            }
            .frame(height: 14)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: nav.index)
            .accessibilityElement()
            .accessibilityLabel("\(nav.index.ar) من \(nav.total.ar)")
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
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            OnboardingHeader().padding(.top, 8)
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
                        Text(subtitle).font(Typo.ui(16, .medium)).foregroundStyle(Palette.ink2)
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
            }
            .scrollIndicators(.hidden)
            // Long steps melt into the footer instead of being cut by it.
            .mask(VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 22)
            })
            if let primary {
                Button(primary, action: onPrimary)
                    // Waiting reads as waiting: plaster with readable ink (black on night plaster was 1.6:1).
                    .buttonStyle(PrimaryButtonStyle(fill: primaryDisabled ? Palette.plaster : Palette.saffron,
                                                    text: primaryDisabled ? Palette.ink2 : Palette.onAccent))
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
        .background(Palette.paper.ignoresSafeArea())
    }
}

// MARK: Steps

private struct WelcomeStep: View {
    var next: () -> Void
    var join: () -> Void
    @State private var appear = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            // Home's own house (the one the user will see every day): afternoon by day, after
            // Isha by night. No separate hero painting.
            GeometryReader { g in
                SkyPainting(moment: .still(scheme == .dark ? .isha : .asr), size: g.size)
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
            }
                .frame(maxWidth: .infinity)
                .frame(height: 400, alignment: .bottom)
                .clipped()
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .scaleEffect(appear ? 1 : 1.04)
                .ignoresSafeArea(edges: .top)
            VStack(spacing: 0) {
                Text(FeatureFlags.lock ? Copy.Onboarding.welcomeTitle : Copy.Onboarding.welcomeTitleNoLock)
                    .font(Typo.display(34))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(FeatureFlags.lock ? Copy.Onboarding.welcomeBodyWithLock : Copy.Onboarding.welcomeBody)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)    // never cut to one line
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                Spacer(minLength: 12)
                Button(Copy.Common.start, action: next)
                    .buttonStyle(PrimaryButtonStyle())
                Button(Copy.Onboarding.haveCode, action: join)
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 6)
                Text(Copy.Onboarding.welcomeFree)
                    .font(Typo.small)
                    .foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 16)
        }
        .background(Palette.paper.ignoresSafeArea())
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
                HStack(spacing: 14) {
                    StickerIcon(name: icon, fallback: fallback, size: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(Typo.display(23)).foregroundStyle(Palette.ink)
                            .lineLimit(1).minimumScaleFactor(0.8).fixedSize()
                        Text(line).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                    }
                    Spacer(minLength: 4)
                    if family {
                        HStack(spacing: -11) {
                            ForEach([AvatarKind.baba, .mama, .son, .daughter]) { k in
                                Avatar(name: k.label, colorIndex: 0, kind: k, size: 30, ring: Palette.card)
                            }
                        }
                        .fixedSize()
                    }
                    // Both lead on: the shared chevron, on both.
                    Chevron()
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
                TextField(Copy.Onboarding.namePlaceholder, text: $name)
                    .font(Typo.display(22, bold: false))
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit { if !name.isEmpty { save() } }
                    .padding(16)
                    .background(Palette.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.edge, lineWidth: 2))
                    .padding(14)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Palette.edge, lineWidth: 2))
                Text(Copy.Onboarding.avatarLabel).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                AvatarPicker(selection: $avatar)
                Label(Copy.Onboarding.namePrivacy, systemImage: "lock.fill")
                    .font(Typo.small).foregroundStyle(Palette.ink2)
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
                    Text(verbatim: "\(hours >= 3 && hours <= 10 ? "ساعات" : "ساعة") \(Copy.Onboarding.phoneUnit)")
                        .font(Typo.display(20, bold: false)).foregroundStyle(Palette.ink2)
                }
                .frame(maxWidth: .infinity)
                Slider(value: Binding(get: { Double(hours) }, set: { hours = Int($0.rounded()) }), in: 1...10, step: 1)
                    .tint(Palette.saffron)
                Text(Copy.Onboarding.phoneReaction(hours))
                    .font(Typo.bodyBold).foregroundStyle(Palette.palm)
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
        let percent = max(1, Int((Double(minutes) * 100 / (Double(hours) * 60)).rounded()))
        StepScaffold(title: Copy.Onboarding.costTitle, subtitle: Copy.Onboarding.costSubtitle,
                     primary: Copy.Onboarding.showMeHow, onPrimary: next) {
            VStack(alignment: .leading, spacing: 12) {
                stat("icon-phone", "clock.fill", Copy.Common.hours(hours * 7), Copy.Onboarding.costWeek)
                stat("icon-calendar-gap", "calendar", Copy.Common.days(Int((Double(hours) * 365 / 24).rounded())), Copy.Onboarding.costYear)
                stat("icon-mushaf", "book.closed.fill", nil, Copy.Onboarding.costKhatm(khatmDays))
                Text(Copy.Onboarding.costRamadan(minutes, percent))
                    .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.saffronSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.top, 4)
                Text(Copy.Onboarding.costHope).font(Typo.bodyBold).foregroundStyle(Palette.palm)
                HStack {
                    Text(Copy.Onboarding.costNote).font(Typo.small).foregroundStyle(Palette.ink3)
                    Spacer()
                    ShareLink(item: Copy.Onboarding.costShareText(hours, khatmDays)) {
                        Label(Copy.Onboarding.costShare, systemImage: "square.and.arrow.up")
                            .font(Typo.captionBold).foregroundStyle(Palette.ink)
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
    @Binding var choice: GoalChoice
    /// Family or invited: say this is one's own reading, apart from the house's shared khatmah.
    var forFamily = false
    var next: () -> Void

    var body: some View {
        StepScaffold(art: "icon-mushaf", title: Copy.Onboarding.goalTitle,
                     subtitle: forFamily ? Copy.Onboarding.goalSubtitleFamily : Copy.Onboarding.goalSubtitle,
                     primary: Copy.Common.next, onPrimary: next) {
            VStack(spacing: 10) {
                if let window = model.ramadanWindow {
                    let days = window.end.days(since: window.start) + 1
                    ForEach(1...3, id: \.self) { n in
                        option(title: Copy.Onboarding.khatmahsBy(n),
                               detail: Copy.Onboarding.planLine(WirdPlanner.pagesPerDay(khatmahs: n, days: days)),
                               selected: choice == .khatmahs(n)) { choice = .khatmahs(n) }
                    }
                }
                dailyOption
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
                HStack(spacing: 8) {
                    ForEach([2, 5, 10, 20], id: \.self) { p in
                        Button { choice = .daily(p) } label: {
                            Text(Copy.Common.pages(p))
                                .font(Typo.captionBold)
                                .foregroundStyle(selectedPages == p ? Palette.onAccent : Palette.ink)
                                .frame(maxWidth: .infinity).frame(height: 40)
                                .background(selectedPages == p ? Palette.saffron : Palette.card, in: Capsule())
                                .overlay(Capsule().stroke(selectedPages == p ? Palette.saffron.edgeShade : Palette.edge, lineWidth: 2))
                        }
                        .buttonStyle(StepButtonStyle(radius: 20, lift: 2, edge: selectedPages == p ? Palette.saffron.stepShade : Palette.lift))
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: selectedPages)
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
            return WirdPlanner.pagesPerDay(khatmahs: n, days: w.end.days(since: w.start) + 1)
        }
    }

    var body: some View {
        let slots = model.settings.readingSlots
        let split = WirdPlanner.prayerSplit(pages, over: slots)
        StepScaffold(title: Copy.Onboarding.planWhenTitle, subtitle: Copy.Onboarding.planWhenSubtitle,
                     primary: Copy.Common.ok, onPrimary: next) {
            VStack(alignment: .leading, spacing: 16) {
                Text(Copy.Onboarding.planLine(pages)).font(Typo.display(40)).foregroundStyle(Palette.ink)
                HStack(spacing: 0) {
                    ForEach(PrayerSlot.obligatory, id: \.self) { slot in
                        let on = slots.contains(slot)
                        Button { toggle(slot) } label: {
                            VStack(spacing: 5) {
                                PrayerSky(slot: slot, side: 52)
                                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                    .saturation(on ? 1 : 0.1)
                                    .opacity(on ? 1 : 0.55)
                                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .strokeBorder(on ? Palette.edge : Palette.ink3,
                                                      style: StrokeStyle(lineWidth: 2, dash: on ? [] : [4, 3])))
                                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .fill(Palette.lift).offset(y: on ? 3 : 0).opacity(on ? 1 : 0))
                                    .padding(.bottom, 3)
                                    .overlay(alignment: .topLeading) {
                                        if on { CheckDot(kind: .chosen, size: 22).offset(x: -7, y: -7) }
                                    }
                                Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, .bold)).foregroundStyle(on ? Palette.ink : Palette.ink3)
                            }
                        }
                        // The raised edge sits under the tile only. StepButtonStyle put it behind the whole
                        // label, which hid the prayer name in a black block.
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .sensoryFeedback(.selection, trigger: slots)
                VStack(spacing: 10) {
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        if split[i] > 0 {
                            HStack {
                                Text(Copy.Home.afterPrayer(Copy.Prayer.name(slot))).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                Spacer()
                                Text(Copy.Common.pages(split[i])).font(Typo.display(15)).foregroundStyle(Palette.ink)
                            }
                        }
                    }
                }
                .panel(padding: 14)
                .animation(.spring(response: 0.3), value: slots)
                if case .khatmahs = choice, let w = model.ramadanWindow, model.today < w.start {
                    Label(Copy.Onboarding.planRamadanNote, systemImage: "moon.stars")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Text(Copy.Onboarding.planReassure).font(Typo.caption).foregroundStyle(Palette.ink2)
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
                     primary: done ? Copy.Common.next : Copy.Onboarding.tryWait, primaryDisabled: !done, onPrimary: next) {
            VStack(spacing: 12) {
                if let basmala = quran.displayParts(VerseRef(sura, 1)).basmala {
                    Text(basmala).font(Typo.quran(24)).foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity)
                }
                ForEach(1...count, id: \.self) { aya in
                    if !read.contains(aya) {
                        DemoVerseCard(number: aya, text: quran.displayParts(VerseRef(sura, aya)).body,
                                      current: focus == aya, tap: { focus = aya }) {
                            withAnimation(.spring(response: 0.35)) {
                                _ = read.insert(aya)
                                focus = (1...count).first { !read.contains($0) } ?? count
                            }
                        }
                    }
                }
                if done {
                    // The reward, after the reading: Home's house (Asr, for Surat al-Asr; Isha at
                    // night), and its door swings open, as Home's will when a day's reading is done.
                    GeometryReader { g in
                        SkyPainting(moment: .still(scheme == .dark ? .isha : .asr), size: g.size, doorOpen: doorOpen)
                            .frame(width: g.size.width, height: g.size.height)
                    }
                    .aspectRatio(1 / 0.62, contentMode: .fit)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .padding(.horizontal, -22)
                    .transition(.opacity)
                    .accessibilityHidden(true)
                    .onAppear { withAnimation(.easeInOut(duration: 1.2).delay(0.5)) { doorOpen = true } }
                    Label(Copy.Reader.suraDone, systemImage: "checkmark.seal.fill")
                        .font(Typo.bodyBold).foregroundStyle(Palette.palm)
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
    let tap: () -> Void
    let markRead: () -> Void
    @State private var drag: CGFloat = 0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VerseCard(number: number, text: text, current: current, night: scheme == .dark,
                  fontSize: 25, tap: tap)
            .offset(x: drag)
            .simultaneousGesture(DragGesture(minimumDistance: 20)
                .onChanged { value in
                    guard current, abs(value.translation.width) > abs(value.translation.height) else { return }
                    drag = value.translation.width
                }
                .onEnded { value in
                    if current, abs(value.translation.width) >= 70,
                       abs(value.translation.width) > abs(value.translation.height) {
                        markRead()
                    }
                    withAnimation(.easeOut(duration: 0.2)) { drag = 0 }
                })
            .accessibilityAction(named: Text(Copy.Reader.markVerse)) { if current { markRead() } }
    }
}

private struct LocationStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var locating = false
    @State private var picking = false
    @State private var locator = LocationService()

    var body: some View {
        StepScaffold(title: Copy.Onboarding.locationTitle, subtitle: Copy.Onboarding.locationBody,
                     primary: Copy.Onboarding.useMyLocation, secondary: Copy.Onboarding.pickCity,
                     onPrimary: {
                         locating = true
                         Task {
                             if let loc = await locator.locate() { model.settings.location = loc }
                             locating = false
                             if model.settings.location != nil { next() } else { picking = true }
                         }
                     },
                     onSecondary: { picking = true }) {
            VStack(spacing: 12) {
                if let times = model.prayerTimes {
                    HStack {
                        ForEach(PrayerSlot.obligatory, id: \.self) { slot in
                            VStack(spacing: 4) {
                                Text(Copy.Prayer.name(slot)).font(Typo.captionBold).foregroundStyle(Palette.ink)
                                Text(times.time(slot).map { $0.clock(model.timeZone).arabicDigits } ?? "")
                                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .panel(padding: 12)
                    Text(model.settings.effectiveLocation.cityName ?? "")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                if locating { ProgressView() }
            }
        }
        .sheet(isPresented: $picking) {
            CityPicker(current: model.settings.location?.cityName) { city in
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
            ScreenHeader(title: Copy.Onboarding.pickCity, tile: .close({ dismiss() }))
                .padding(.horizontal, Metrics.gutter).padding(.top, 22)
            TextField(Copy.Common.search, text: $query)
                .font(Typo.body)
                .padding(14)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.edge, lineWidth: 2))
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
                                        if city.name == current { CheckDot(kind: .chosen, size: 24) }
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
        .background(Palette.sheet)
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
                            CheckDot(kind: .chosen, size: 22)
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
                    .foregroundStyle(Palette.ink2)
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
        StepScaffold(art: "icon-bell", title: Copy.Onboarding.notifyTitle, subtitle: Copy.Onboarding.notifyBody,
                     primary: Copy.Onboarding.notifyAllow, secondary: Copy.Common.later,
                     onPrimary: {
                         Task {
                             _ = await model.notifications.requestPermission()
                             await model.rescheduleNotifications()
                             next()
                         }
                     },
                     onSecondary: next) {
            VStack(spacing: 10) {
                let i = model.prayerSplit.firstIndex { $0 > 0 } ?? 2
                let slot = PrayerSlot.obligatory[i]
                notificationPreview(title: Copy.Prayer.name(slot), body: Copy.Notify.prayerWithPages(slot, pages: model.prayerSplit[i]), time: "الآن")
                notificationPreview(title: Copy.Notify.wirdTitle, body: Copy.Notify.wirdBody, time: "٩:٣٠ م")
                    .opacity(0.7)
                    .scaleEffect(0.96)
                Label(Copy.Onboarding.notifyNoAds, systemImage: "hand.raised.fill")
                    .font(Typo.captionBold).foregroundStyle(Palette.palm)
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
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Spacer()
                    Text(time).font(Typo.small).foregroundStyle(Palette.ink3)
                }
                Text(body).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
        .panel(padding: 14)
    }
}

/// «نجهّز خطتك…» then «خطة حمزة جاهزة»: the house windows light one by one while each part of
/// the plan is ticked off, then the plan itself with today's real times.
private struct ReadyStep: View {
    @Environment(AppModel.self) private var model
    let choice: GoalChoice
    let intent: OnboardingFlow.Intent
    var next: () -> Void
    @State private var ticked = 0
    @State private var built = ScreenshotMode.screen == "onboarding-ready"

    private var pages: Int {
        switch choice {
        case .daily(let p): return p
        case .khatmahs(let n):
            guard let w = model.ramadanWindow else { return 5 }
            return WirdPlanner.pagesPerDay(khatmahs: n, days: w.end.days(since: w.start) + 1)
        }
    }

    private var checklist: [String] {
        var items = [Copy.Onboarding.buildingPrayerTimes(model.settings.effectiveLocation.cityName ?? ""),
                     Copy.Onboarding.buildingSplit(pages),
                     Copy.Onboarding.buildingReminders]
        if intent != .me { items.append(Copy.Onboarding.buildingHouse) }
        return items
    }

    var body: some View {
        let name = model.settings.displayName
        if built {
            ready(name: name)
        } else {
            VStack(spacing: 22) {
                Spacer()
                HStack(spacing: 10) {
                    ForEach(0..<6, id: \.self) { i in
                        ZStack {
                            Image(Art.windowDark).resizable().scaledToFit()
                            Image(Art.windowLit).resizable().scaledToFit()
                                .opacity(i < ticked * 2 ? 1 : 0)
                                .shadow(color: Color(hex: 0xFFD27A).opacity(i < ticked * 2 ? 0.9 : 0), radius: 8)
                        }
                        .frame(height: 46)
                    }
                }
                .animation(.easeOut(duration: 0.45), value: ticked)
                .padding(.vertical, 18).padding(.horizontal, 16)
                .background(PlasterWall().clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.edge, lineWidth: 2))
                Text(Copy.Onboarding.building(name)).font(Typo.display(24)).foregroundStyle(Palette.ink)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(checklist.enumerated()), id: \.offset) { i, item in
                        Label(item, systemImage: i < ticked ? "checkmark.circle.fill" : "circle.dotted")
                            .font(Typo.bodyBold)
                            .foregroundStyle(i < ticked ? Palette.ink : Palette.ink3)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .background(Palette.paper.ignoresSafeArea())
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
        return StepScaffold(title: Copy.Onboarding.readyTitle(name), subtitle: Copy.Onboarding.readySubtitle,
                            primary: Copy.Onboarding.readyGo, onPrimary: next) {
            VStack(alignment: .leading, spacing: 14) {
                if let daysToRamadan {
                    Label(Copy.Onboarding.readyRamadan(daysToRamadan), systemImage: "moon.stars.fill")
                        .font(Typo.captionBold).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .dashed(padding: 14, radius: 18)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(daysToRamadan == nil ? Copy.Onboarding.planLine(pages) : Copy.Onboarding.planLineRamadan(pages))
                        .font(Typo.display(daysToRamadan == nil ? 30 : 26)).foregroundStyle(Palette.ink)
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        if split[i] > 0 {
                            HStack(spacing: 12) {
                                PrayerSky(slot: slot, side: 34)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Palette.edge, lineWidth: 2))
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(Copy.Home.afterPrayer(Copy.Prayer.name(slot))).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                    Text(model.prayerTimes?.time(slot)?.clock(model.timeZone).arabicDigits ?? "")
                                        .font(Typo.small).foregroundStyle(Palette.ink2)
                                }
                                Spacer()
                                Text(Copy.Common.pages(split[i])).font(Typo.display(15)).foregroundStyle(Palette.ink)
                            }
                        }
                    }
                }
                .panel(padding: 16)
                if intent == .family {
                    Label(Copy.Onboarding.readyFamily, systemImage: "house.fill").font(Typo.captionBold).foregroundStyle(Palette.red)
                } else if intent == .join {
                    Label(Copy.Onboarding.readyJoin, systemImage: "house.fill").font(Typo.captionBold).foregroundStyle(Palette.red)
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
                     primary: Copy.Onboarding.startFree, secondary: model.store.offersTrial ? Copy.Paywall.ctaTrial(model.store.trialLength) : Copy.Paywall.ctaBuy,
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
                            CheckDot(kind: .chosen, size: 22)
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
        .sheet(isPresented: $paywall) { PaywallView(onFinish: { paywall = false; done() }).paperSheet(Palette.night) }
    }
}

/// The offer's actual duration; the reminder depends on notification permission.
struct TrialTimeline: View {
    var duration: String
    var showReminder = true
    var onNight = false

    /// Full-width rows: the Arabic captions get a whole line each instead of a third.
    var body: some View {
        let ink = onNight ? Palette.onNight : Palette.ink
        let ink2 = onNight ? Palette.onNight.opacity(0.7) : Palette.ink2
        // Each picture says its line: Plus opens (its lilac ＋), we remind you, billing starts.
        var steps: [(icon: IconTile, title: String, body: String)] = [
            (IconTile(symbol: "plus", color: Palette.lilac, size: 36), Copy.Onboarding.trialToday, Copy.Onboarding.trialTodayBody)
        ]
        if showReminder {
            steps.append((IconTile(symbol: "bell.fill", size: 36), Copy.Onboarding.trialDay2, Copy.Onboarding.trialDay2Body))
        }
        steps.append((IconTile(symbol: "creditcard.fill", size: 36), Copy.Onboarding.trialEnd(duration), Copy.Onboarding.trialDay3Body))
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 0) {
                        step.icon
                        if i < steps.count - 1 {
                            TimelineLink().stroke(ink2, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                                .frame(width: 2, height: 16)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title).font(Typo.captionBold).foregroundStyle(ink)
                        Text(step.body).font(Typo.small).foregroundStyle(ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 2)
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private struct TimelineLink: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.midX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)); return p
        }
    }
}
