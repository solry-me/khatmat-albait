import SwiftUI
import WirdCore

/// «الإعدادات», after Sukoon's grouped cards: each group is a card with a title and a line under
/// it, and each row has a flat icon tile, a name, a hint and one control. Rows that open something
/// end with ‹ (inside the app) or ↖ (outside it); switches are switches. See design/PRESSABLE.md.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var paywall = false
    @State private var cityPicker = false
    @State private var goalSheet = false
    @State private var record = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if !model.isPremium {
                    SettingsGroup(title: Copy.Paywall.title, subtitle: Copy.Paywall.trialBadge) {
                        Button { paywall = true } label: {
                            SettingsRow(symbol: "star.fill", color: Palette.saffron, title: Copy.Settings.plusRow) { Chevron() }
                        }
                        .buttonStyle(.plain)
                    }
                }

                SettingsGroup(title: Copy.Settings.wird, subtitle: Copy.Settings.wirdHint) {
                    Button { record = true } label: {
                        SettingsRow(symbol: "flame.fill", color: Palette.red, title: Copy.Record.title,
                                    subtitle: Copy.Home.streak(model.streak)) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    DashedDivider()
                    Button { goalSheet = true } label: {
                        SettingsRow(symbol: "target", color: Palette.saffron, title: Copy.Settings.goal,
                                    subtitle: goalDescription) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    DashedDivider()
                    SettingsRow(symbol: "sunrise.fill", color: Palette.saffronSoft, title: Copy.Settings.resetTime) {
                        Picker(Copy.Settings.resetTime, selection: $model.settings.resetRule) {
                            Text(Copy.Settings.resetAfterFajr).tag(AppSettings.ResetRule.afterFajr)
                            Text(Copy.Settings.resetMidnight).tag(AppSettings.ResetRule.midnight)
                        }
                        .labelsHidden()
                    }
                    DashedDivider()
                    SettingsRow(symbol: "pause.fill", color: Palette.plaster, title: Copy.Settings.pauseToday,
                                subtitle: Copy.Settings.pauseHint) {
                        Toggle(Copy.Settings.pauseToday, isOn: Binding(get: { model.state.pausedDays.contains(model.today) },
                                                                       set: { _ in model.pauseToday() }))
                            .labelsHidden()
                    }
                    DashedDivider()
                    SettingsRow(symbol: "sun.horizon.fill", color: Palette.sky, title: Copy.Settings.followSky,
                                subtitle: Copy.Settings.followSkyHint) {
                        Toggle(Copy.Settings.followSky, isOn: Binding(get: { model.settings.skyFollowsTime },
                                                                      set: { model.settings.followSky = $0 }))
                            .labelsHidden()
                    }
                }

                SettingsGroup(title: Copy.Settings.prayer, subtitle: Copy.Settings.prayerHint) {
                    Button { cityPicker = true } label: {
                        SettingsRow(symbol: "location.fill", color: Palette.blueSoft, title: Copy.Settings.location,
                                    subtitle: model.settings.effectiveLocation.cityName) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    DashedDivider()
                    SettingsRow(symbol: "clock.fill", color: Palette.lilac, title: Copy.Settings.method) {
                        Picker(Copy.Settings.method, selection: $model.settings.method) {
                            Text(verbatim: "\(Copy.Settings.automatic) (\(Copy.Prayer.method(PrayerMethod.forCountry(model.settings.location?.countryCode))))")
                                .tag(PrayerMethod?.none)
                            ForEach(PrayerMethod.allCases, id: \.self) { m in
                                Text(Copy.Prayer.method(m)).tag(PrayerMethod?.some(m))
                            }
                        }
                        .labelsHidden()
                    }
                    DashedDivider()
                    SettingsRow(symbol: "sun.max.fill", color: Palette.saffronSoft, title: Copy.Settings.asrHanafi) {
                        Toggle(Copy.Settings.asrHanafi, isOn: $model.settings.hanafiAsr).labelsHidden()
                    }
                    DashedDivider()
                    SettingsRow(symbol: "moon.fill", color: Palette.plaster, title: Copy.Settings.hijriAdjust,
                                subtitle: model.settings.hijriAdjustment == 0 ? Copy.Settings.noAdjustment
                                    : (model.settings.hijriAdjustment > 0 ? "+" : "−") + abs(model.settings.hijriAdjustment).ar) {
                        Stepper(Copy.Settings.hijriAdjust, value: $model.settings.hijriAdjustment, in: -2...2).labelsHidden()
                    }
                    DashedDivider()
                    SettingsRow(symbol: "bell.fill", color: Palette.saffron, title: Copy.Settings.reminders,
                                subtitle: Copy.Settings.remindersHint) {
                        Toggle(Copy.Settings.reminders, isOn: $model.settings.prayerReminders).labelsHidden()
                    }
                    DashedDivider()
                    SettingsRow(symbol: "book.fill", color: Palette.palmSoft, title: Copy.Settings.split,
                                subtitle: Copy.Settings.splitHint) {
                        Toggle(Copy.Settings.split, isOn: $model.settings.splitAfterPrayers).labelsHidden()
                    }
                    if model.settings.splitAfterPrayers { prayerChips }
                }

                SettingsGroup(title: Copy.Settings.subscription) {
                    Button { Task { await model.store.restore() } } label: {
                        SettingsRow(symbol: "arrow.clockwise", color: Palette.sky, title: Copy.Paywall.restore) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    DashedDivider()
                    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                        Link(destination: url) {
                            SettingsRow(symbol: "creditcard.fill", color: Palette.saffron, title: Copy.Settings.manageSubscription) { OutArrow() }
                        }
                        DashedDivider()
                    }
                    Link(destination: Config.privacyURL) {
                        SettingsRow(symbol: "hand.raised.fill", color: Palette.palmSoft, title: Copy.Paywall.privacy) { OutArrow() }
                    }
                    DashedDivider()
                    Link(destination: Config.termsURL) {
                        SettingsRow(symbol: "doc.text.fill", color: Palette.lilac, title: Copy.Paywall.terms) { OutArrow() }
                    }
                }

                SettingsGroup(title: Copy.Settings.about) {
                    // Credits are reading, not controls: plain text.
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.Settings.tanzilCredit)
                        Text(Copy.Settings.fontCredit)
                        Text(Copy.Settings.prayerCredit)
                    }
                    .font(Typo.caption)
                    .foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
                    DashedDivider()
                    Link(destination: Config.tanzilURL) {
                        SettingsRow(symbol: "globe", color: Palette.blueSoft, title: "tanzil.net") { OutArrow() }
                    }
                    DashedDivider()
                    SettingsRow(symbol: "shippingbox.fill", color: Palette.redSoft, title: Copy.Settings.version) {
                        Text(verbatim: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .tint(Palette.palm)
        .background(Palette.paper.ignoresSafeArea())
        .sheet(isPresented: $record) { RecordView().paperSheet() }
        .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
        .sheet(isPresented: $cityPicker) {
            CityPicker { city in model.settings.location = city.location; cityPicker = false }
        }
        .sheet(isPresented: $goalSheet) { GoalEditor().paperSheet() }
        .onChange(of: model.settings) { _, _ in Task { await model.rescheduleNotifications() } }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            RoundStepButton(symbol: "xmark", label: Copy.Common.done) { dismiss() }
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.Settings.title).font(Typo.display(28)).foregroundStyle(Palette.ink)
                Text(Copy.Settings.subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
            Spacer()
        }
        .padding(.top, 22)
    }

    /// Which prayers the pages follow: choices, so raised until chosen (chosen sits pressed in).
    private var prayerChips: some View {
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
                            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
                            .frame(maxWidth: .infinity).frame(height: 36)
                            .background(Capsule().fill(on ? Palette.saffron : Palette.card))
                            .overlay(Capsule().strokeBorder(Palette.edge, lineWidth: 2))
                    }
                    .buttonStyle(StepButtonStyle(radius: 18, lift: on ? 0 : 3))
                    .padding(.top, on ? 3 : 0)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var goalDescription: String {
        switch model.state.goal {
        case .daily(let p): return "\(Copy.Common.pages(p)) يوميًا"
        case .khatmah(let n, _, _): return Copy.Onboarding.khatmahsBy(n)
        }
    }
}

/// A settings group: a raised card with a title and a line under it, rows inside.
private struct SettingsGroup<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Typo.display(21)).foregroundStyle(Palette.ink)
            if let subtitle {
                Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(padding: 18, radius: Metrics.heroRadius, lift: 4)
    }
}

/// One row: a flat icon tile, a name with an optional hint, and its one control at the end.
private struct SettingsRow<Trailing: View>: View {
    let symbol: String
    let color: Color
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, color: color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// Dashed line between rows.
private struct DashedDivider: View {
    var body: some View {
        Rectangle()
            .fill(.clear)
            .frame(height: 1)
            .overlay(Line().stroke(Palette.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])))
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path(); p.move(to: CGPoint(x: rect.minX, y: rect.midY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)); return p
        }
    }
}

/// Opens a screen inside the app.
private struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
    }
}

/// Opens something outside the app.
private struct OutArrow: View {
    var body: some View {
        Image(systemName: "arrow.up.left").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink3)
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
