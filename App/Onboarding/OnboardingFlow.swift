import SwiftUI
import WirdCore

/// Welcome → goal → plan → (apps, Phase B) → location → reminders → free vs Plus.
/// The price is disclosed on the first screen and the last screen offers "start free" as a full
/// button, because "a paywall sprung at the end of setup" is the top complaint in Saudi reviews.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, goal, plan, location, notify, plus

        init?(screen: String) {
            switch screen {
            case "onboarding-welcome": self = .welcome
            case "onboarding-goal": self = .goal
            case "onboarding-plan": self = .plan
            case "onboarding-location": self = .location
            case "onboarding-notify": self = .notify
            case "onboarding-plus": self = .plus
            default: return nil
            }
        }
    }

    @Environment(AppModel.self) private var model
    @State var startStep: Step
    @State private var step: Step = .welcome
    @State private var choice: GoalChoice = .khatmahs(1)

    var body: some View {
        ZStack {
            switch step {
            case .welcome: WelcomeStep { go(.goal) }
            case .goal: GoalStep(choice: $choice) { applyGoal(); go(.plan) }
            case .plan: PlanStep(choice: choice) { go(.location) }
            case .location: LocationStep { go(.notify) }
            case .notify: NotifyStep { go(.plus) }
            case .plus: PlusStep { finish() }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
        .onAppear {
            step = startStep
            if model.ramadanWindow == nil { choice = .daily(5) }
        }
    }

    private func go(_ next: Step) {
        withAnimation { step = next }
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
        model.settings.onboardingDone = true
        Analytics.track(.onboardingDone)
    }
}

enum GoalChoice: Hashable {
    case khatmahs(Int)
    case daily(Int)
}

// MARK: Steps

private struct StepDots: View {
    let current: OnboardingFlow.Step
    var onDark = false
    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingFlow.Step.allCases, id: \.self) { s in
                Capsule()
                    .fill(s.rawValue <= current.rawValue ? (onDark ? Palette.onNight : Palette.ink) : (onDark ? Palette.onNight.opacity(0.25) : Palette.line))
                    .frame(width: s == current ? 18 : 6, height: 6)
            }
        }
        .animation(.spring(response: 0.4), value: current)
    }
}

private struct WelcomeStep: View {
    var next: () -> Void
    @State private var appear = false

    var body: some View {
        ZStack {
            SkyBackground(phase: .dawn).ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                ZStack {
                    ArchProgress(progress: appear ? 0.62 : 0.0, done: false)
                        .frame(width: 168, height: 198)
                    Text(Copy.appName).font(Typo.display(30)).foregroundStyle(Palette.onNight).padding(.top, 70)
                }
                Text(Copy.Onboarding.welcomeTitle)
                    .font(Typo.display(36))
                    .foregroundStyle(Palette.onNight)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .padding(.top, 34)
                Text(FeatureFlags.lock ? Copy.Onboarding.welcomeBody : Copy.Onboarding.welcomeBodyNoLock)
                    .font(Typo.body)
                    .foregroundStyle(Palette.onNight.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 32)
                    .padding(.top, 14)
                Spacer()
                Button(Copy.Common.start, action: next)
                    .buttonStyle(PrimaryButtonStyle(fill: Palette.onNight, text: Palette.night))
                    .padding(.horizontal, 24)
                Text(Copy.Onboarding.welcomeFree)
                    .font(Typo.small)
                    .foregroundStyle(Palette.onNight.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
                    .padding(.horizontal, 30)
                    .padding(.bottom, 14)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.6).delay(0.2)) { appear = true } }
    }
}

private struct StepScaffold<Content: View>: View {
    let step: OnboardingFlow.Step
    let title: String
    var subtitle: String?
    let primary: String
    var primaryDisabled = false
    var secondary: String?
    var onPrimary: () -> Void
    var onSecondary: (() -> Void)?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StepDots(current: step).padding(.top, 12)
            Text(title).font(Typo.display(32)).foregroundStyle(Palette.ink).padding(.top, 26)
            if let subtitle {
                Text(subtitle).font(Typo.body).foregroundStyle(Palette.ink2).padding(.top, 4)
            }
            content.padding(.top, 22)
            Spacer(minLength: 12)
            Button(primary, action: onPrimary)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(primaryDisabled)
            if let secondary, let onSecondary {
                Button(secondary, action: onSecondary)
                    .buttonStyle(QuietButtonStyle())
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .background(Palette.paper.ignoresSafeArea())
    }
}

private struct GoalStep: View {
    @Environment(AppModel.self) private var model
    @Binding var choice: GoalChoice
    var next: () -> Void

    var body: some View {
        StepScaffold(step: .goal, title: Copy.Onboarding.goalTitle, subtitle: Copy.Onboarding.goalSubtitle,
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
                                .foregroundStyle(selectedPages == p ? Palette.paper : Palette.ink)
                                .frame(maxWidth: .infinity).frame(height: 40)
                                .background(selectedPages == p ? Palette.ink : Palette.card, in: Capsule())
                                .overlay(Capsule().stroke(Palette.line))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: selectedPages)
    }

    private func option(title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(selected ? Palette.ink : Palette.line, lineWidth: 1.5)
                    if selected { Circle().fill(Palette.ink).padding(5) }
                }
                .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Text(detail).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer()
            }
            .padding(16)
            .background(selected ? Palette.raised : Palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(selected ? Palette.ink : Palette.line, lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selected)
    }
}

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
        let split = WirdPlanner.prayerSplit(pages)
        StepScaffold(step: .plan, title: Copy.Onboarding.planTitle, primary: Copy.Common.ok, onPrimary: next) {
            VStack(alignment: .leading, spacing: 18) {
                Text(Copy.Onboarding.planLine(pages)).font(Typo.display(44)).foregroundStyle(Palette.ink)
                Text(split.min() == split.max() ? Copy.Onboarding.planSplit(split[0]) : Copy.Onboarding.planSplitUneven(split.min() ?? 0, split.max() ?? 0))
                    .font(Typo.bodyBold).foregroundStyle(Palette.dawn)
                HStack(spacing: 0) {
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        VStack(spacing: 8) {
                            Text(split[i].ar)
                                .font(Typo.display(24))
                                .foregroundStyle(Palette.ink)
                                .frame(width: 50, height: 50)
                                .background(Palette.card, in: Circle())
                                .overlay(Circle().stroke(Palette.line))
                            Text(Copy.Prayer.name(slot)).font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 18)
                .background(alignment: .center) {
                    Rectangle().fill(Palette.line).frame(height: 1).padding(.horizontal, 40).offset(y: -12)
                }
                if case .khatmahs = choice, let w = model.ramadanWindow, model.today < w.start {
                    Label("حتى رمضان: ٥ صفحات يوميًا للتهيئة، ثم تبدأ الخطة في أول يوم من رمضان.", systemImage: "moon.stars")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Text(Copy.Onboarding.planReassure).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
    }
}

private struct LocationStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void
    @State private var locating = false
    @State private var picking = false
    @State private var locator = LocationService()

    var body: some View {
        StepScaffold(step: .location, title: Copy.Onboarding.locationTitle, subtitle: Copy.Onboarding.locationBody,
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
                    .card()
                    Text(model.settings.effectiveLocation.cityName ?? "")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                if locating { ProgressView() }
            }
        }
        .sheet(isPresented: $picking) {
            CityPicker { city in
                model.settings.location = city.location
                picking = false
                next()
            }
        }
    }
}

struct CityPicker: View {
    var pick: (Cities.City) -> Void
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List(Cities.all.filter { query.isEmpty || $0.name.contains(query) }) { city in
                Button { pick(city) } label: {
                    Text(city.name).foregroundStyle(Palette.ink)
                }
            }
            .searchable(text: $query)
            .navigationTitle(Copy.Onboarding.pickCity)
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

private struct NotifyStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void

    var body: some View {
        StepScaffold(step: .notify, title: Copy.Onboarding.notifyTitle, subtitle: Copy.Onboarding.notifyBody,
                     primary: Copy.Onboarding.notifyAllow, secondary: Copy.Common.later,
                     onPrimary: {
                         Task {
                             _ = await model.notifications.requestPermission()
                             await model.rescheduleNotifications()
                             next()
                         }
                     },
                     onSecondary: next) {
            // A preview of exactly what the reminder looks like.
            VStack(spacing: 10) {
                notificationPreview(title: Copy.Prayer.name(.asr), body: Copy.Notify.prayerWithPages(.asr, pages: model.prayerSplit[2]), time: "الآن")
                notificationPreview(title: Copy.Notify.wirdTitle, body: Copy.Notify.wirdBody, time: "٩:٣٠ م")
                    .opacity(0.7)
                    .scaleEffect(0.96)
            }
            .padding(.top, 12)
        }
    }

    private func notificationPreview(title: String, body: String, time: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Palette.night)
                .overlay(ArchShape().stroke(Color(hex: 0xF0B47A), lineWidth: 1.5).padding(.horizontal, 10).padding(.vertical, 7))
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Spacer()
                    Text(time).font(Typo.small).foregroundStyle(Palette.ink3)
                }
                Text(body).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Palette.line))
    }
}

private struct PlusStep: View {
    @Environment(AppModel.self) private var model
    var done: () -> Void
    @State private var paywall = false

    var body: some View {
        StepScaffold(step: .plus, title: Copy.Onboarding.plusTitle,
                     primary: Copy.Onboarding.startFree, secondary: Copy.Paywall.ctaTrial,
                     onPrimary: done, onSecondary: { paywall = true }) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.Onboarding.plusFreeHeader).font(Typo.captionBold).foregroundStyle(Palette.sage)
                    ForEach(Copy.Onboarding.plusFree, id: \.self) { item in
                        Label(item, systemImage: "checkmark").font(Typo.body).foregroundStyle(Palette.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(Copy.Onboarding.plusPaidHeader).font(Typo.captionBold).foregroundStyle(Palette.dawn)
                        Spacer()
                        Text("\(model.store.yearly?.displayPrice ?? "٩٩ ر.س") سنويًا · \(Copy.Paywall.trialBadge)")
                            .font(Typo.captionBold).foregroundStyle(Palette.ink2)
                    }
                    ForEach([Copy.Paywall.benefitApps, Copy.Paywall.benefitCircles, Copy.Paywall.benefitStats], id: \.self) { item in
                        Label(item, systemImage: "plus").font(Typo.body).foregroundStyle(Palette.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
        }
        .sheet(isPresented: $paywall) { PaywallView(onFinish: { paywall = false; done() }) }
    }
}
