import SwiftUI
import WirdCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false
    @State private var cityPicker = false
    @State private var goalSheet = false
    @State private var record = false
    @Environment(\.dismiss) private var dismiss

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
                                Image("AppIconPreview").resizable().scaledToFill()
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Palette.edge, lineWidth: 2))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Copy.Paywall.title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                                    Text(Copy.Paywall.trialBadge).font(Typo.caption).foregroundStyle(Palette.ink2)
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Palette.card)

                Section(Copy.Settings.wird) {
                    Button { record = true } label: {
                        LabeledContent(Copy.Record.title, value: Copy.Home.streak(model.streak))
                    }
                    .foregroundStyle(Palette.ink)
                    Button { goalSheet = true } label: {
                        LabeledContent(Copy.Settings.goal, value: goalDescription)
                    }
                    .foregroundStyle(Palette.ink)
                    Toggle(isOn: Binding(get: { model.settings.skyFollowsTime }, set: { model.settings.followSky = $0 })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.Settings.followSky)
                            Text(Copy.Settings.followSkyHint).font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    }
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
                .listRowBackground(Palette.card)

                Section(Copy.Settings.prayer) {
                    Button { cityPicker = true } label: {
                        LabeledContent(Copy.Settings.location, value: model.settings.effectiveLocation.cityName ?? "")
                    }
                    .foregroundStyle(Palette.ink)
                    Picker(Copy.Settings.method, selection: $model.settings.method) {
                        Text(verbatim: "\(Copy.Settings.automatic) (\(Copy.Prayer.method(PrayerMethod.forCountry(model.settings.location?.countryCode))))")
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
                    if model.settings.splitAfterPrayers {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Copy.Onboarding.planWhenTitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                            HStack(spacing: 6) {
                                ForEach(PrayerSlot.obligatory, id: \.self) { slot in
                                    let on = model.settings.readingSlots.contains(slot)
                                    Button {
                                        var s = model.settings.readingSlots
                                        if on { if s.count > 1 { s.remove(slot) } } else { s.insert(slot) }
                                        model.settings.readingPrayers = s.count == PrayerSlot.obligatory.count ? nil : s
                                    } label: {
                                        Text(Copy.Prayer.name(slot))
                                            .font(Typo.captionBold)
                                            .foregroundStyle(on ? Palette.edge : Palette.ink2)
                                            .frame(maxWidth: .infinity).frame(height: 34)
                                            .background(on ? Palette.saffron : Palette.paper, in: Capsule())
                                            .overlay(Capsule().stroke(on ? Palette.edge : Palette.line, lineWidth: 1.2))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowBackground(Palette.card)

                Section(Copy.Settings.subscription) {
                    Button(Copy.Paywall.restore) { Task { await model.store.restore() } }
                    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                        Link("إدارة الاشتراك", destination: url)
                    }
                    Link(Copy.Paywall.privacy, destination: Config.privacyURL)
                    Link(Copy.Paywall.terms, destination: Config.termsURL)
                }
                .listRowBackground(Palette.card)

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
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            .tint(Palette.saffron)
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle(Copy.Settings.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.Common.done) { dismiss() }.font(Typo.bodyBold).foregroundStyle(Palette.ink)
                }
            }
            .sheet(isPresented: $record) { RecordView().paperSheet() }
            .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
            .sheet(isPresented: $cityPicker) {
                CityPicker { city in model.settings.location = city.location; cityPicker = false }
            }
            .sheet(isPresented: $goalSheet) { GoalEditor().paperSheet() }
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
                        Button(String("\(Copy.Common.pages(p)) يوميًا")) {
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
