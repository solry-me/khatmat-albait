import SwiftUI
import WirdCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false
    @State private var cityPicker = false
    @State private var goalSheet = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    if model.isPremium {
                        Label(Copy.Paywall.active, systemImage: "checkmark.seal.fill").foregroundStyle(Palette.sage)
                    } else {
                        Button { paywall = true } label: {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Palette.night)
                                    ArchShape().stroke(Color(hex: 0xF0B47A), lineWidth: 1.5).padding(.horizontal, 10).padding(.vertical, 7)
                                }
                                .frame(width: 40, height: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Copy.Paywall.title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                    Text(Copy.Paywall.trialBadge).font(Typo.caption).foregroundStyle(Palette.ink2)
                                }
                            }
                        }
                    }
                }

                Section(Copy.Settings.wird) {
                    Button { goalSheet = true } label: {
                        LabeledContent(Copy.Settings.goal, value: goalDescription)
                    }
                    .foregroundStyle(Palette.ink)
                    Picker(Copy.Settings.resetTime, selection: $model.settings.resetRule) {
                        Text(Copy.Settings.resetAfterFajr).tag(AppSettings.ResetRule.afterFajr)
                        Text(Copy.Settings.resetMidnight).tag(AppSettings.ResetRule.midnight)
                    }
                    Toggle(isOn: Binding(get: { model.state.pausedDays.contains(model.today) }, set: { _ in model.pauseToday() })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.Settings.pauseDays)
                            Text(Copy.Settings.pauseHint).font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    }
                }

                Section(Copy.Settings.prayer) {
                    Button { cityPicker = true } label: {
                        LabeledContent(Copy.Settings.location, value: model.settings.effectiveLocation.cityName ?? "")
                    }
                    .foregroundStyle(Palette.ink)
                    Picker(Copy.Settings.method, selection: $model.settings.method) {
                        Text("\(Copy.Settings.automatic) (\(Copy.Prayer.method(PrayerMethod.forCountry(model.settings.location?.countryCode))))")
                            .tag(PrayerMethod?.none)
                        ForEach(PrayerMethod.allCases, id: \.self) { m in
                            Text(Copy.Prayer.method(m)).tag(PrayerMethod?.some(m))
                        }
                    }
                    Toggle(Copy.Settings.asrHanafi, isOn: $model.settings.hanafiAsr)
                    Stepper(value: $model.settings.hijriAdjustment, in: -2...2) {
                        LabeledContent(Copy.Settings.hijriAdjust,
                                       value: model.settings.hijriAdjustment == 0 ? "٠" : (model.settings.hijriAdjustment > 0 ? "+" : "−") + abs(model.settings.hijriAdjustment).ar)
                    }
                    Toggle(Copy.Settings.reminders, isOn: $model.settings.prayerReminders)
                    Toggle(Copy.Settings.split, isOn: $model.settings.splitAfterPrayers)
                }

                Section(Copy.Settings.subscription) {
                    Button(Copy.Paywall.restore) { Task { await model.store.restore() } }
                    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                        Link("إدارة الاشتراك", destination: url)
                    }
                    Link(Copy.Paywall.privacy, destination: Config.privacyURL)
                    Link(Copy.Paywall.terms, destination: Config.termsURL)
                }

                Section(Copy.Settings.about) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.Settings.tanzilCredit)
                        Text(Copy.Settings.fontCredit)
                        Text(Copy.Settings.prayerCredit)
                    }
                    .font(Typo.caption)
                    .foregroundStyle(Palette.ink2)
                    Link("tanzil.net", destination: Config.tanzilURL)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle(Copy.Settings.title)
            .sheet(isPresented: $paywall) { PaywallView() }
            .sheet(isPresented: $cityPicker) {
                CityPicker { city in model.settings.location = city.location; cityPicker = false }
            }
            .sheet(isPresented: $goalSheet) { GoalEditor() }
            .onChange(of: model.settings) { _, _ in Task { await model.rescheduleNotifications() } }
        }
    }

    private var goalDescription: String {
        switch model.state.goal {
        case .daily(let p): return "\(Copy.Common.pages(p)) يوميًا"
        case .khatmah(let n, _, _): return Copy.Onboarding.khatmahsBy(n)
        }
    }
}

/// Change the goal later (same choices as onboarding).
struct GoalEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let w = model.ramadanWindow {
                    Section("رمضان") {
                        ForEach(1...3, id: \.self) { n in
                            Button(Copy.Onboarding.khatmahsBy(n)) {
                                let goal = WirdGoal.khatmah(count: n, start: w.start, end: w.end)
                                if model.today >= w.start { model.setGoal(goal) } else { model.settings.scheduledGoal = goal }
                                dismiss()
                            }
                        }
                    }
                }
                Section(Copy.Onboarding.goalDaily) {
                    ForEach([2, 5, 10, 20], id: \.self) { p in
                        Button("\(Copy.Common.pages(p)) يوميًا") {
                            model.setGoal(.daily(pages: p))
                            model.settings.scheduledGoal = nil
                            dismiss()
                        }
                    }
                }
            }
            .foregroundStyle(Palette.ink)
            .navigationTitle(Copy.Settings.goal)
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium, .large])
    }
}
