import SwiftUI
import WirdCore

/// «الإعدادات», after Sukoon's grouped cards: each group is a card with a title and a line under
/// it, and each row has a flat icon tile, a name, a hint and one control. Rows that open something
/// end with ‹ (inside the app) or ↖ (outside it); switches are switches; a row that acts in place
/// is an `ActionRow` (its name in colour, red when it deletes). See design/CONSISTENCY.md.
struct SettingsView: View {
    /// A row to scroll to as the sheet opens.
    enum Focus: Hashable { case hijri }
    var focus: Focus? = nil

    @Environment(AppModel.self) private var model
    @State private var paywall = false
    @State private var locator = LocationService()
    @State private var cityPicker = false
    @State private var goalSheet = false
    @State private var record = false
    @State private var widgets = false
    @State private var confirmDelete = false
    @State private var deleteResult: String?
    @State private var restoreMessage: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    // Plus is one row (its name, the trial as the hint), so the settings come first.
                    if !model.isPremium {
                        GroupCard {
                            PlusRow(title: Copy.Paywall.title,
                                    subtitle: model.store.offersTrial ? Copy.Paywall.trialBadge(model.store.trialLength) : Copy.Paywall.noTrial) { paywall = true }
                        }
                    }

                    GroupCard(title: Copy.Settings.wird, subtitle: Copy.Settings.wirdHint) {
                        Button { record = true } label: {
                            ListRow(symbol: "calendar", title: Copy.Record.title,
                                    subtitle: Copy.Home.streak(model.streak)) { Chevron() }
                        }
                        .buttonStyle(.plain)
                        DashedDivider()
                        Button { goalSheet = true } label: {
                            ListRow(symbol: "target", title: Copy.Settings.goal,
                                        subtitle: goalDescription) { Chevron() }
                        }
                        .buttonStyle(.plain)
                        DashedDivider()
                        ListRow(symbol: "clock.arrow.circlepath", title: Copy.Settings.resetTime, stacksAtLargeText: true) {
                            Picker(Copy.Settings.resetTime, selection: $model.settings.resetRule) {
                                Text(Copy.Settings.resetAfterFajr).tag(AppSettings.ResetRule.afterFajr)
                                Text(Copy.Settings.resetMidnight).tag(AppSettings.ResetRule.midnight)
                            }
                            .labelsHidden()
                            // The choice keeps its words whole; the row's title wraps instead. At large text
                            // «بعد الفجر» broke mid-word and the row spilled into the next (r63).
                            .fixedSize()
                        }
                        DashedDivider()
                        Button { widgets = true } label: {
                            ListRow(symbol: "square.grid.2x2.fill", title: Copy.Widget.title, subtitle: Copy.Widget.hint) { Chevron() }
                        }
                        .buttonStyle(.plain)
                        // Nothing due today (a finished plan): no pause to offer, unless one is on (r36).
                        if model.targetToday > 0 || model.isPausedToday {
                            DashedDivider()
                            ListRow(symbol: "pause.fill", title: Copy.Settings.pauseToday,
                                        subtitle: Copy.Settings.pauseHint(pause: pauseEffect,
                                                                          lock: FeatureFlags.lock && model.settings.lockEnabled)) {
                                Toggle(Copy.Settings.pauseToday, isOn: Binding(get: { model.isPausedToday },
                                                                               set: { _ in model.pauseToday() }))
                                    .labelsHidden()
                            }
                        }
                    }

                    GroupCard(title: Copy.Settings.prayer, subtitle: Copy.Settings.prayerHint) {
                        Button { locator.cancel(); cityPicker = true } label: {
                            ListRow(symbol: "location.fill", title: Copy.Settings.location,
                                        subtitle: model.settings.effectiveLocation.cityName) { Chevron() }
                        }
                        .buttonStyle(.plain)
                        DashedDivider()
                        ActionRow(symbol: "location.circle", title: locator.locating ? Copy.Settings.locating : Copy.Onboarding.useMyLocation) {
                            locator.locate { fix in
                                if let fix { model.settings.location = fix } else { cityPicker = true }
                            }
                        }
                        .disabled(locator.locating)
                        DashedDivider()
                        // Automatic shows «تلقائية» in the menu and names the method under the row:
                        // «تلقائية (أم القرى)» broke over two lines, splitting the bracket (r41 #7).
                        ListRow(symbol: "clock.fill", title: Copy.Settings.method,
                                subtitle: model.settings.method == nil
                                    ? Copy.Settings.automaticMethod(Copy.Prayer.method(model.settings.effectiveLocation.automaticMethod)) : nil,
                                stacksAtLargeText: true) {
                            Picker(Copy.Settings.method, selection: $model.settings.method) {
                                Text(Copy.Settings.automatic)
                                    .tag(PrayerMethod?.none)
                                ForEach(PrayerMethod.allCases, id: \.self) { m in
                                    Text(Copy.Prayer.method(m)).tag(PrayerMethod?.some(m))
                                }
                            }
                            .labelsHidden()
                        }
                        DashedDivider()
                        ListRow(symbol: "sun.max.fill", title: Copy.Settings.asrHanafi) {
                            Toggle(Copy.Settings.asrHanafi, isOn: $model.settings.hanafiAsr).labelsHidden()
                        }
                        DashedDivider()
                        ListRow(symbol: "moon.fill", title: Copy.Settings.hijriAdjust,
                                    subtitle: model.settings.hijriAdjustment == 0 ? Copy.Settings.noAdjustment
                                        : (model.settings.hijriAdjustment > 0 ? "+" : "−") + abs(model.settings.hijriAdjustment).ar) {
                            Stepper(Copy.Settings.hijriAdjust, value: $model.settings.hijriAdjustment, in: -2...2).labelsHidden()
                        }
                        .id(Focus.hijri)
                        if let year = model.ramadanLengthYear {
                            DashedDivider()
                            ListRow(symbol: "moon.stars.fill", title: Copy.Settings.ramadanLength,
                                    subtitle: Copy.Settings.ramadanLengthHint, stacksAtLargeText: true) {
                                Picker(Copy.Settings.ramadanLength, selection: Binding(
                                    get: { model.hijri.monthLength(year: year, month: HijriDate.ramadan) },
                                    set: { model.settings.setRamadanLength($0, for: year) })) {
                                    Text(Copy.Settings.ramadanDays(29)).tag(29)
                                    Text(Copy.Settings.ramadanDays(30)).tag(30)
                                }
                                .labelsHidden()
                            }
                        }
                        DashedDivider()
                        ListRow(symbol: "bell.fill", title: Copy.Settings.reminders,
                                    subtitle: Copy.Settings.remindersHint) {
                            Toggle(Copy.Settings.reminders, isOn: model.reminderBinding(\.prayerReminders)).labelsHidden()
                        }
                        DashedDivider()
                        ListRow(symbol: "book.fill", title: Copy.Settings.readingReminders,
                                subtitle: Copy.Settings.readingRemindersHint) {
                            Toggle(Copy.Settings.readingReminders, isOn: model.reminderBinding(\.readingEnabled)).labelsHidden()
                        }
                        DashedDivider()
                        NightReminderControl()
                        if model.remindersDenied, let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            DashedDivider()
                            Link(destination: url) {
                                ListRow(symbol: "gear", title: Copy.Settings.notificationSettings) { OutArrow() }
                            }
                        }
                        // Home's sky follows the prayer times, so it lives with them, not under «القراءة»
                        // (whose line promises the goal, the record and when the day starts). Kept apart
                        // from the Hanafi Asr row so the two suns are not side by side.
                        DashedDivider()
                        ListRow(symbol: "sun.horizon.fill", title: Copy.Settings.followSky,
                                    subtitle: Copy.Settings.followSkyHint) {
                            Toggle(Copy.Settings.followSky, isOn: Binding(get: { model.settings.skyFollowsTime },
                                                                          set: { model.settings.followSky = $0 }))
                                .labelsHidden()
                        }
                        DashedDivider()
                        ListRow(symbol: "book.fill", title: Copy.Settings.split,
                                    subtitle: Copy.Settings.splitHint) {
                            Toggle(Copy.Settings.split, isOn: $model.settings.splitAfterPrayers).labelsHidden()
                        }
                        if model.settings.splitAfterPrayers { prayerChoices }
                    }

                    GroupCard(title: Copy.Settings.subscription) {
                        if model.settings.trialEndsAt != nil {
                            ListRow(symbol: "bell.fill", title: Copy.Settings.trialReminder) {
                                Toggle(Copy.Settings.trialReminder, isOn: model.reminderBinding(\.trialEnabled)).labelsHidden()
                            }
                            DashedDivider()
                        }
                        ActionRow(symbol: "arrow.clockwise", title: Copy.Paywall.restore) {
                            Task {
                                await model.store.restore()
                                if let error = model.store.lastError {
                                    restoreMessage = error
                                } else if !model.store.hasPlus {
                                    restoreMessage = Copy.Paywall.nothingToRestore
                                }
                            }
                        }
                        .alert(restoreMessage ?? "", isPresented: Binding(get: { restoreMessage != nil }, set: { if !$0 { restoreMessage = nil } })) {
                            Button(Copy.Common.ok) {}
                        }
                        DashedDivider()
                        if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                            Link(destination: url) {
                                ListRow(symbol: "creditcard.fill", title: Copy.Settings.manageSubscription) { OutArrow() }
                            }
                            DashedDivider()
                        }
                        Link(destination: Config.termsURL) {
                            ListRow(symbol: "doc.text.fill", title: Copy.Paywall.terms) { OutArrow() }
                        }
                    }

                    // The privacy policy and deleting what the family house keeps on the server
                    // (Apple requires in-app deletion, anonymous accounts included).
                    GroupCard(title: Copy.Settings.yourData, subtitle: Copy.Settings.yourDataHint) {
                        Link(destination: Config.privacyURL) {
                            ListRow(symbol: "hand.raised.fill", title: Copy.Paywall.privacy) { OutArrow() }
                        }
                        DashedDivider()
                        ActionRow(symbol: "trash.fill", title: Copy.Settings.deleteData,
                                  subtitle: Copy.Settings.deleteDataHint, role: .destructive) { confirmDelete = true }
                    }
                    .confirmationDialog(Copy.Settings.deleteConfirmTitle, isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button(Copy.Settings.deleteConfirm, role: .destructive) {
                            Task {
                                let ok = await model.circles.deleteMyData()
                                deleteResult = ok ? (model.circles.deletedOnPhoneOnly ? Copy.Settings.deletedOnPhone : Copy.Settings.deleted)
                                    : (model.circles.lastError ?? Copy.Circle.connectionFailed)
                            }
                        }
                        Button(Copy.Common.cancel, role: .cancel) {}
                    } message: {
                        Text(Copy.Settings.deleteConfirmBody)
                    }
                    .alert(deleteResult ?? "", isPresented: Binding(get: { deleteResult != nil }, set: { if !$0 { deleteResult = nil } })) {
                        Button(Copy.Common.ok) {}
                    }

                    GroupCard(title: Copy.Settings.about) {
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
                            ListRow(symbol: "globe", title: "tanzil.net") { OutArrow() }
                        }
                        DashedDivider()
                        ListRow(symbol: "info.circle.fill", title: Copy.Settings.version) {
                            Text(verbatim: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                                .font(Typo.caption).foregroundStyle(Palette.ink2)
                        }
                    }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            // "-screenshot settings-data" opens at the end, on «بياناتك».
            .defaultScrollAnchor(ScreenshotMode.screen == "settings-data" ? .bottom : nil)
            .task(id: focus) {
                // Home's link lands on its row once the sheet has settled ("settings-eid": the
                // Ramadan length row beside it).
                guard let focus = focus ?? (ScreenshotMode.screen == "settings-eid" ? .hijri : nil) else { return }
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation { proxy.scrollTo(focus, anchor: .center) }
            }
        }
        // Menus read in ink (palm means done; the switches carry their own palm).
        .tint(Palette.ink)
        .toggleStyle(SwitchStyle())
        .plainPage()
        .sheet(isPresented: $record) { RecordView().paperSheet() }
        .sheet(isPresented: $widgets) { WidgetsSheet().paperSheet() }
        .sheet(isPresented: $paywall) { PaywallView().paperSheet() }
        .onDisappear { locator.cancel() }
        .sheet(isPresented: $cityPicker) {
            CityPicker(current: model.settings.location?.cityName) { city in
                locator.cancel()
                model.settings.location = city.location
                cityPicker = false
            }
                .paperSheet()
        }
        .sheet(isPresented: $goalSheet) { GoalEditor().paperSheet() }
        .task {
            if ScreenshotMode.screen?.hasSuffix("-goal") == true { goalSheet = true }
            if ScreenshotMode.screen?.hasSuffix("-city") == true { cityPicker = true }
            if ScreenshotMode.screen?.hasPrefix("settings-widgets") == true { widgets = true }
        }
    }

    private var header: some View {
        ScreenHeader(title: Copy.Settings.title, subtitle: Copy.Settings.subtitle)
            .padding(.top, 22)
    }

    private var prayerChoices: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.Onboarding.planWhenTitle).font(Typo.caption).foregroundStyle(Palette.ink2)
            PrayerChoices(columnSpacing: 6) { _, slot, asRow in
                let on = model.settings.readingSlots.contains(slot)
                let toggle = {
                    var slots = model.settings.readingSlots
                    if on {
                        guard slots.count > 1 else { return }
                        slots.remove(slot)
                    } else {
                        slots.insert(slot)
                    }
                    model.settings.readingPrayers = slots.count == PrayerSlot.obligatory.count ? nil : slots
                }
                if asRow {
                    Button(action: toggle) {
                        HStack {
                            PrayerAllocationRow(slot: slot, title: Copy.Prayer.name(slot), pages: 0,
                                                lit: on, titleColor: on ? Palette.ink : Palette.inkSoft)
                            ListCheck(kind: .chosen).opacity(on ? 1 : 0)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                } else {
                    Button(action: toggle) {
                        Text(Copy.Prayer.name(slot)).font(Typo.captionBold)
                    }
                    .buttonStyle(ChoiceChipStyle(on: on, height: 36))
                }
            }
        }
        .padding(.vertical, 8)
    }

    /// What Home and the plan say: before Ramadan the warm-up and then the khatmah; a khatmah
    /// with its real finish day, so a week's delay into Shawwal shows here too (r31).
    /// What «إيقاف اليوم» does to today's pages: spread over a khatmah's days ahead, wait for later
    /// on its last day or after it, or nothing at all for a daily wird.
    private var pauseEffect: Copy.Settings.PauseEffect {
        guard let end = model.khatmahEnd, !model.state.isKhatmahGoalFinished else { return .rest }
        return end > model.today ? .spreads : .waits
    }

    private var goalDescription: String {
        if let scheduled = model.settings.scheduledGoal, case let .khatmah(n, _, _, _) = scheduled,
           case let .daily(p) = model.state.goal {
            return Copy.Settings.warmUpThen(pages: p, khatmahs: n)
        }
        switch model.state.goal {
        case .daily(let p): return Copy.Onboarding.planLine(p)
        case let .khatmah(n, _, end, _):
            let finish = model.hijri.date(for: end)
            return Copy.Settings.khatmahsUntil(n, day: finish.day, month: ArabicDate.monthName(finish.month, genitive: true))
        }
    }
}

/// Change the goal later: the same header as every sheet and the same option cards as onboarding.
struct GoalEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ScreenHeader(title: Copy.Settings.goal)
                    .padding(.top, 22)
                    .padding(.bottom, 8)
                if let w = model.ramadanWindow {
                    SectionHeader(title: Copy.Settings.goalRamadan)
                    if model.today < w.start, let end = model.khatmahEnd, end >= w.start, !model.state.isKhatmahGoalFinished {
                        Text(Copy.Settings.ramadanReplacesPlan)
                            .font(Typo.caption).foregroundStyle(Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(model.ramadanKhatmahChoices, id: \.self) { n in
                        let goal = model.hijri.ramadanGoal(count: n, window: w)
                        OptionCard(title: Copy.Onboarding.khatmahsBy(n), selected: isCurrent(goal)) {
                            // Reapplying the checked plan would erase all progress before today.
                            if !isCurrent(goal) { model.chooseRamadanGoal(count: n) }
                            dismiss()
                        }
                    }
                }
                SectionHeader(title: Copy.Onboarding.goalDaily).padding(.top, 8)
                ForEach([2, 5, 10, 20], id: \.self) { p in
                    OptionCard(title: Copy.Onboarding.planLine(p), selected: isCurrent(.daily(pages: p))) {
                        model.setGoal(.daily(pages: p))
                        model.settings.scheduledGoal = nil
                        dismiss()
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium, .large])
    }

    /// The goal in force (or waiting for Ramadan) matches this one: the same kind and amount.
    private func isCurrent(_ goal: WirdGoal) -> Bool {
        let current = model.settings.scheduledGoal ?? model.state.goal
        return current.matchesGoalChoice(goal, hijri: model.hijri)
    }
}
