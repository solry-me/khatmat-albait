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
    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingFlow.Step.allCases, id: \.self) { s in
                Capsule()
                    .fill(s.rawValue <= current.rawValue ? Palette.saffron : Palette.card)
                    .overlay(Capsule().stroke(Palette.edge.opacity(0.85), lineWidth: 1.2))
                    .frame(width: s == current ? 22 : 8, height: 8)
            }
        }
        .animation(.spring(response: 0.4), value: current)
    }
}

private struct WelcomeStep: View {
    var next: () -> Void
    @State private var appear = false

    var body: some View {
        VStack(spacing: 0) {
            // The home scene, already composed to melt into the page at its foot.
            Image(Art.heroClosed)
                .resizable().scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 470, alignment: .bottom)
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
                Text(FeatureFlags.lock ? Copy.Onboarding.welcomeBody : Copy.Onboarding.welcomeBodyNoLock)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink2)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                Spacer(minLength: 12)
                Button(Copy.Common.start, action: next)
                    .buttonStyle(PrimaryButtonStyle())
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

private struct StepScaffold<Content: View>: View {
    let step: OnboardingFlow.Step
    var art: String?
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
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let art {
                        // A cut-out that stands on the page (soft contact shadow), or hangs into it.
                        ZStack(alignment: .bottom) {
                            if !Art.hangs(art) {
                                Ellipse().fill(Palette.edge.opacity(0.12))
                                    .frame(width: 200, height: 14).blur(radius: 6).offset(y: 3)
                            }
                            Image(art).resizable().scaledToFit()
                                .frame(height: Art.hangs(art) ? 190 : 176)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, Art.hangs(art) ? -24 : 14)
                        .accessibilityHidden(true)
                    }
                    Text(title).font(Typo.display(30)).foregroundStyle(Palette.ink).padding(.top, 20)
                    if let subtitle {
                        Text(subtitle).font(Typo.body).foregroundStyle(Palette.ink2).padding(.top, 4)
                    }
                    content.padding(.top, 18)
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            Button(primary, action: onPrimary)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(primaryDisabled)
            if let secondary, let onSecondary {
                Button(secondary, action: onSecondary)
                    .buttonStyle(QuietButtonStyle())
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
        .background(Palette.paper.ignoresSafeArea())
    }
}

private struct GoalStep: View {
    @Environment(AppModel.self) private var model
    @Binding var choice: GoalChoice
    var next: () -> Void

    var body: some View {
        StepScaffold(step: .goal, art: Art.cutRehal, title: Copy.Onboarding.goalTitle, subtitle: Copy.Onboarding.goalSubtitle,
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
                                .foregroundStyle(Palette.edge)
                                .frame(maxWidth: .infinity).frame(height: 40)
                                .background(selectedPages == p ? Palette.saffron : Palette.card, in: Capsule())
                                .overlay(Capsule().stroke(Palette.edge.opacity(0.85), lineWidth: 1.2))
                        }
                        .buttonStyle(StepButtonStyle(radius: 20, lift: 2))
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
                    Circle().fill(selected ? Palette.saffron : Palette.paper)
                    Circle().stroke(Palette.edge.opacity(0.85), lineWidth: 1.5)
                    if selected { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Palette.edge) }
                }
                .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Text(detail).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer()
            }
            .modifier(OptionBackground(selected: selected))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// Selected options are raised saffron stickers; the rest lie flat on the page with a thin line.
/// (Dashes are kept for things still to do.)
private struct OptionBackground: ViewModifier {
    let selected: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if selected {
            content.sticker(padding: 14, fill: Palette.saffronSoft, radius: 18)
        } else {
            content
                .padding(14)
                .background(Palette.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Palette.line, lineWidth: 1.5))
                .padding(.bottom, 3)
        }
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
                Text(Copy.Onboarding.planLine(pages)).font(Typo.display(42)).foregroundStyle(Palette.ink)
                Badge(text: split.min() == split.max() ? Copy.Onboarding.planSplit(split[0]) : Copy.Onboarding.planSplitUneven(split.min() ?? 0, split.max() ?? 0))
                VStack(spacing: 12) {
                    ForEach(Array(PrayerSlot.obligatory.enumerated()), id: \.element) { i, slot in
                        HStack(spacing: 12) {
                            Image(Art.sky(slot.rawValue)).resizable().scaledToFill()
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.2))
                            Text(Copy.Home.afterPrayer(Copy.Prayer.name(slot))).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(Copy.Common.pages(split[i])).font(Typo.display(15)).foregroundStyle(Palette.ink)
                        }
                        if i < 4 {
                            Rectangle().fill(.clear).frame(height: 1)
                                .overlay(Line().stroke(Palette.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])))
                        }
                    }
                }
                .sticker(padding: 14)
                if case .khatmahs = choice, let w = model.ramadanWindow, model.today < w.start {
                    Label("حتى رمضان: ٥ صفحات يوميًا للتهيئة، ثم تبدأ الخطة في أول يوم من رمضان.", systemImage: "moon.stars")
                        .font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Text(Copy.Onboarding.planReassure).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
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
        StepScaffold(step: .location, art: Art.cutTown, title: Copy.Onboarding.locationTitle, subtitle: Copy.Onboarding.locationBody,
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
                    .dashed(padding: 12)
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
                    Text(city.name).font(Typo.body).foregroundStyle(Palette.ink)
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
        StepScaffold(step: .notify, art: Art.cutLantern, title: Copy.Onboarding.notifyTitle, subtitle: Copy.Onboarding.notifyBody,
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
                notificationPreview(title: Copy.Prayer.name(.asr), body: Copy.Notify.prayerWithPages(.asr, pages: model.prayerSplit[2]), time: "الآن")
                notificationPreview(title: Copy.Notify.wirdTitle, body: Copy.Notify.wirdBody, time: "٩:٣٠ م")
                    .opacity(0.7)
                    .scaleEffect(0.96)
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
        .sticker(padding: 14, fill: Palette.raised, radius: 20, lift: 2)
    }
}

private struct PlusStep: View {
    @Environment(AppModel.self) private var model
    var done: () -> Void
    @State private var paywall = false

    var body: some View {
        StepScaffold(step: .plus, art: Art.cutDoor, title: Copy.Onboarding.plusTitle,
                     primary: Copy.Onboarding.startFree, secondary: Copy.Paywall.ctaTrial,
                     onPrimary: done, onSecondary: { paywall = true }) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 9) {
                    Badge(text: Copy.Onboarding.plusFreeHeader, fill: Palette.palmSoft)
                    ForEach(Copy.Onboarding.plusFree, id: \.self) { item in
                        Label(item, systemImage: "checkmark").font(Typo.body).foregroundStyle(Palette.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .sticker(padding: 14)
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Badge(text: Copy.Onboarding.plusPaidHeader)
                        Spacer()
                        Text("\(model.store.yearly?.displayPrice ?? "٩٩ ر.س") سنويًا · \(Copy.Paywall.trialBadge)")
                            .font(Typo.captionBold).foregroundStyle(Palette.ink2)
                    }
                    // Only what exists today: the lock is listed once it ships.
                    ForEach((FeatureFlags.lock ? [Copy.Paywall.benefitApps] : []) + [Copy.Paywall.benefitCircles, Copy.Paywall.benefitStats], id: \.self) { item in
                        Label(item, systemImage: "plus").font(Typo.body).foregroundStyle(Palette.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Palette.card.opacity(0.6), in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Palette.line, lineWidth: 1.5))
            }
        }
        .sheet(isPresented: $paywall) { PaywallView(onFinish: { paywall = false; done() }).paperSheet(Palette.night) }
    }
}
