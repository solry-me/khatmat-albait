import SwiftUI
import WirdCore

/// «الإعدادات», after Sukoon's grouped cards: each group is a card with a title and a line under
/// it, and each row has a flat icon tile, a name, a hint and one control. Rows that open something
/// end with ‹ (inside the app) or ↖ (outside it); switches are switches; a row that acts in place
/// is an `ActionRow` (its name in colour, red when it deletes). See design/CONSISTENCY.md.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var cityPicker = false
    @State private var timesSheet = false
    @State private var goalSheet = false
    @State private var record = false
    @State private var widgets = false
    @State private var faceSheet = false
    @State private var pagesSheet = false
    @State private var confirmDelete = false
    @State private var deleteResult: String?
    @State private var restoreMessage: String?
    @State private var unsent: EmailToUs?
    /// It doesn't show that it is under way, and pressed again it answered twice.
    @State private var restoring = false
    /// «مشهد الرئيسية حسب مواقيت الصلاة» as it was pressed, until the app has turned to it.
    @State private var followsSky: Bool?

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                #if DEBUG || TEST_COPY
                if TestDesk.isOffered { TestDeskRow() }
                #endif

                // Plus is one row (its name, the trial as the hint), so the settings come first.
                PlusRow()

                // Short groups by what you came to change: the reading, the reminders, the times,
                // the look. They were two, the second of thirteen rows, each under a line that only
                // listed what the rows below it say. How the times are worked out, set once if ever,
                // is a page of its own.
                GroupCard(title: Copy.Settings.wird) {
                    // The goal is its pages, prayer by prayer, unless there is a khatmah to choose (around
                    // Ramadan) or one to leave: its day is fixed, so the pages alone couldn't change it.
                    Button { if model.ramadanWindow == nil && !model.dayTotalIsFixed { pagesSheet = true } else { goalSheet = true } } label: {
                        ListRow(symbol: "target", title: Copy.Settings.goal,
                                    subtitle: goalDescription) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                    Button { record = true } label: {
                        ListRow(symbol: "calendar", title: Copy.Record.title,
                                subtitle: Copy.Home.streak(model.streak)) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                    ListRow(symbol: "book.fill", title: Copy.Settings.split, controlSpeaks: true) {
                        Toggle(Copy.Settings.split, isOn: $model.settings.splitAfterPrayers).labelsHidden()
                    }
                    if model.settings.splitAfterPrayers, model.dayTotalIsFixed || model.ramadanWindow != nil {
                        RowDivider()
                        Button { pagesSheet = true } label: {
                            ListRow(symbol: "list.number", title: Copy.Settings.pagesPerPrayer) { Chevron() }
                        }
                        .buttonStyle(.plain)
                    }
                    RowDivider()
                    ListRow(symbol: "clock.arrow.circlepath", title: Copy.Settings.resetTime, stacksAtLargeText: true, controlSpeaks: true) {
                        Picker(Copy.Settings.resetTime, selection: $model.settings.resetRule) {
                            Text(Copy.Settings.resetAfterFajr).tag(AppSettings.ResetRule.afterFajr)
                            Text(Copy.Settings.resetMidnight).tag(AppSettings.ResetRule.midnight)
                        }
                        .labelsHidden()
                        // The choice keeps its words whole; the row's title wraps instead. At large text «بعد الفجر»
                        // broke mid-word and the row spilled into the next.
                        .fixedSize()
                    }
                    // Nothing due today (a finished plan): no pause to offer, unless one is on.
                    if model.targetToday > 0 || model.isPausedToday {
                        RowDivider()
                        ListRow(symbol: "pause.fill", title: Copy.Settings.pauseToday,
                                    subtitle: Copy.Settings.pauseHint(pause: pauseEffect, lock: lockHint),
                                    controlSpeaks: true) {
                            Toggle(Copy.Settings.pauseToday, isOn: Binding(get: { model.isPausedToday },
                                                                           set: { _ in model.pauseToday() }))
                                .labelsHidden()
                        }
                    }
                }

                GroupCard(title: Copy.Settings.remindersTitle) {
                    ListRow(symbol: "bell.fill", title: Copy.Settings.reminders, controlSpeaks: true) {
                        Toggle(Copy.Settings.reminders, isOn: model.reminderBinding(\.prayerReminders)).labelsHidden()
                    }
                    RowDivider()
                    ListRow(symbol: "book.fill", title: Copy.Settings.readingReminders,
                            subtitle: Copy.Settings.readingRemindersHint, controlSpeaks: true) {
                        Toggle(Copy.Settings.readingReminders, isOn: model.reminderBinding(\.readingEnabled)).labelsHidden()
                    }
                    RowDivider()
                    NightReminderControl()
                    if model.remindersDenied, let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        RowDivider()
                        Link(destination: url) {
                            ListRow(symbol: "gear", title: Copy.Settings.notificationSettings) { OutArrow() }
                        }
                    }
                }

                GroupCard(title: Copy.Settings.prayer) {
                    Button { cityPicker = true } label: {
                        ListRow(symbol: "location.fill", title: Copy.Settings.location,
                                    subtitle: model.settings.effectiveLocation.cityName) { Chevron() }
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                    Button { timesSheet = true } label: {
                        ListRow(symbol: "clock.fill", title: Copy.Settings.calculation,
                                subtitle: Copy.Prayer.method(model.settings.method ?? model.settings.effectiveLocation.automaticMethod)) { Chevron() }
                    }
                    .buttonStyle(.plain)
                }

                // How the app looks: your face in it, Home's sky, and its faces outside the app.
                GroupCard(title: Copy.Settings.appearance) {
                    Button { faceSheet = true } label: {
                        ListRow(title: Copy.Settings.face, subtitle: Copy.Settings.faceHint) {
                            Avatar(name: model.settings.displayName, kind: model.myFace, size: 40, ring: nil)
                        } trailing: { Chevron() }
                    }
                    .buttonStyle(.plain)
                    RowDivider()
                    ListRow(symbol: "sun.horizon.fill", title: Copy.Settings.followSky,
                                subtitle: Copy.Settings.followSkyHint, controlSpeaks: true) {
                        Toggle(Copy.Settings.followSky, isOn: Binding(get: { followsSky ?? model.settings.skyFollowsTime },
                                                                      set: { followsSky = $0 }))
                            .labelsHidden()
                    }
                    RowDivider()
                    Button { widgets = true } label: {
                        ListRow(symbol: "square.grid.2x2.fill", title: Copy.Widget.title, subtitle: Copy.Widget.hint) { Chevron() }
                    }
                    .buttonStyle(.plain)
                }

                GroupCard(title: Copy.Settings.subscription) {
                    if model.settings.trialEndsAt != nil {
                        ListRow(symbol: "bell.fill", title: Copy.Settings.trialReminder, controlSpeaks: true) {
                            Toggle(Copy.Settings.trialReminder, isOn: model.reminderBinding(\.trialEnabled)).labelsHidden()
                        }
                        RowDivider()
                    }
                    ActionRow(symbol: "arrow.clockwise", title: Copy.Paywall.restore) {
                        restoring = true
                        Task {
                            restoreMessage = await model.store.restore() ? Copy.Paywall.restored : model.store.lastError
                            restoring = false
                        }
                    }
                    .disabled(restoring)
                    .alert(restoreMessage ?? "", isPresented: Binding(get: { restoreMessage != nil }, set: { if !$0 { restoreMessage = nil } })) {
                        Button(Copy.Common.ok) {}
                    }
                    RowDivider()
                    if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                        Link(destination: url) {
                            ListRow(symbol: "creditcard.fill", title: Copy.Settings.manageSubscription) { OutArrow() }
                        }
                        RowDivider()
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
                    RowDivider()
                    ActionRow(symbol: "trash.fill", title: Copy.Settings.deleteData,
                              subtitle: Copy.Settings.deleteDataHint, role: .destructive) { confirmDelete = true }
                        // Asked of the service: closed and opened again, this page didn't know that one was under way.
                        .disabled(model.circles.deleting)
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
                    Button { EmailToUs(subject: Copy.Settings.contactSubject).open(orShow: $unsent) } label: {
                        ListRow(symbol: "envelope.fill", title: Copy.Settings.contact, subtitle: Copy.Settings.contactHint) { OutArrow() }
                    }
                    .buttonStyle(.plain)
                    .showsAddress(of: $unsent)
                    RowDivider()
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
                    RowDivider()
                    Link(destination: Config.tanzilURL) {
                        ListRow(symbol: "globe", title: "tanzil.net") { OutArrow() }
                    }
                    RowDivider()
                    ListRow(symbol: "info.circle.fill", title: Copy.Settings.version) {
                        Text(verbatim: Config.version)
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        // "-screenshot settings-data" opens at the end, on «بياناتك».
        .defaultScrollAnchor(ScreenshotMode.screen == "settings-data" ? .bottom : nil)
        // Menus read in ink (palm means done; the switches carry their own palm).
        .tint(Palette.ink)
        .toggleStyle(SwitchStyle())
        .plainPage()
        .task(id: followsSky) {
            // It can turn everything from night to day: once the switch has slid across, together, as in the mushaf's
            // settings.
            guard followsSky != nil else { return }
            try? await Task.sleep(for: .milliseconds(260))
            if !Task.isCancelled { turnSky() }
        }
        .onDisappear(perform: turnSky)
        .sheet(isPresented: $record) { RecordView(height: RecordView.fitting(model)).paperSheet() }
        .sheet(isPresented: $widgets) { WidgetsSheet().paperSheet() }
        .sheet(isPresented: $faceSheet) { FaceSheet().paperSheet() }
        .sheet(isPresented: $pagesSheet) { PagesSheet().paperSheet() }
        .sheet(isPresented: $timesSheet) { CalculationSheet().paperSheet() }
        .sheet(isPresented: $cityPicker) {
            CityPicker(current: model.settings.location?.cityName, here: { fix in
                model.settings.location = fix
                cityPicker = false
            }) { city in
                model.settings.location = city.location
                cityPicker = false
            }
            .paperSheet()
        }
        .sheet(isPresented: $goalSheet) { GoalEditor(current: goalDescription).paperSheet() }
        .task {
            if ScreenshotMode.screen?.hasSuffix("-goal") == true { goalSheet = true }
            if ScreenshotMode.screen?.hasSuffix("-city") == true { cityPicker = true }
            if ["settings-eid", "settings-times"].contains(ScreenshotMode.screen) { timesSheet = true }
            if ScreenshotMode.screen?.hasPrefix("settings-widgets") == true { widgets = true }
            if ScreenshotMode.screen == "settings-face" { faceSheet = true }
            if ScreenshotMode.screen == "settings-pages" { pagesSheet = true }
        }
    }

    private func turnSky() {
        guard let follows = followsSky else { return }
        followsSky = nil
        guard follows != model.settings.skyFollowsTime else { return }
        Dissolve.over { model.settings.followSky = follows }
    }

    private var header: some View {
        ScreenHeader(title: Copy.Settings.title)
            .padding(.top, 22)
    }

    /// What «استراحة اليوم» does to today's pages: spread over a khatmah's days ahead, wait for later
    /// on its last day or after it, or nothing at all for a daily wird.
    private var pauseEffect: Copy.Settings.PauseEffect {
        guard let end = model.khatmahEnd, !model.state.isKhatmahGoalFinished else { return .rest }
        return end > model.today ? .spreads : .waits
    }

    /// What today's rest does to the lock, when there is one and it is on.
    private var lockHint: String? { FeatureFlags.lock && model.settings.lockEnabled ? Copy.Settings.lockOpens : nil }

    /// What Home and the plan say: before Ramadan the warm-up and then the khatmah; a khatmah with its real finish day,
    /// so a week's delay into Shawwal shows here too.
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

/// How the prayer times and the Hijri date are worked out: set once, if ever, so it has a page of its
/// own instead of four rows among the day's settings.
struct CalculationSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        FittedSheet(about: 520) {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(title: Copy.Settings.calculation).padding(.top, 22)
                GroupCard {
                    // Automatic shows «تلقائية» in the menu and names the method under the row: «تلقائية (أم القرى)»
                    // broke over two lines, splitting the bracket.
                    ListRow(symbol: "clock.fill", title: Copy.Settings.method,
                            subtitle: model.settings.method == nil
                                ? Copy.Settings.automaticMethod(Copy.Prayer.method(model.settings.effectiveLocation.automaticMethod)) : nil,
                            stacksAtLargeText: true, controlSpeaks: true) {
                        Picker(Copy.Settings.method, selection: $model.settings.method) {
                            Text(Copy.Settings.automatic)
                                .tag(PrayerMethod?.none)
                            ForEach(PrayerMethod.allCases, id: \.self) { m in
                                Text(Copy.Prayer.method(m)).tag(PrayerMethod?.some(m))
                            }
                        }
                        .labelsHidden()
                    }
                    RowDivider()
                    ListRow(symbol: "sun.max.fill", title: Copy.Settings.asrHanafi, controlSpeaks: true) {
                        Toggle(Copy.Settings.asrHanafi, isOn: $model.settings.hanafiAsr).labelsHidden()
                    }
                    RowDivider()
                    ListRow(symbol: "moon.fill", title: Copy.Settings.hijriAdjust,
                                subtitle: Copy.Settings.hijriShift(model.settings.hijriAdjustment)) {
                        Stepper(Copy.Settings.hijriAdjust, value: $model.settings.hijriAdjustment, in: -2...2).labelsHidden()
                            // Said as it moves: the words that change are beside it.
                            .accessibilityValue(Copy.Settings.hijriShift(model.settings.hijriAdjustment))
                    }
                    if let year = model.ramadanLengthYear {
                        RowDivider()
                        ListRow(symbol: "moon.stars.fill", title: Copy.Settings.ramadanLength,
                                subtitle: Copy.Settings.ramadanLengthHint, stacksAtLargeText: true, controlSpeaks: true) {
                            Picker(Copy.Settings.ramadanLength, selection: Binding(
                                get: { model.hijri.monthLength(year: year, month: HijriDate.ramadan) },
                                set: { model.settings.setRamadanLength($0, for: year) })) {
                                Text(Copy.Settings.ramadanDays(29)).tag(29)
                                Text(Copy.Settings.ramadanDays(30)).tag(30)
                            }
                            .labelsHidden()
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .tint(Palette.ink)
        .toggleStyle(SwitchStyle())
    }
}

/// Change the goal later: the same header as every sheet and the same option cards as onboarding.
struct GoalEditor: View {
    @Environment(AppModel.self) private var model
    /// The goal in force, in words.
    let current: String
    @Environment(\.dismiss) private var dismiss
    @State private var pages = false

    var body: some View {
        FittedSheet(about: 480) {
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
                        OptionCard(title: Copy.Settings.khatmahCount(n), selected: isCurrent(goal)) {
                            // Reapplying the checked plan would erase all progress before today.
                            if !isCurrent(goal) { model.chooseRamadanGoal(count: n) }
                            dismiss()
                        }
                    }
                }
                if model.ramadanWindow == nil, model.dayTotalIsFixed {
                    OptionCard(title: current, selected: true) { dismiss() }
                }
                let daily: Int? = { if case .daily(let p) = model.settings.scheduledGoal ?? model.state.goal { return p } else { return nil } }()
                OptionCard(title: Copy.Onboarding.goalDaily, detail: daily.map(Copy.Onboarding.planLine), selected: daily != nil) {
                    if daily == nil {
                        model.setGoal(.daily(pages: 5))
                        model.settings.scheduledGoal = nil
                    }
                    pages = true
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $pages) { PagesSheet().paperSheet() }
    }

    /// The goal in force (or waiting for Ramadan) matches this one: the same kind and amount.
    private func isCurrent(_ goal: WirdGoal) -> Bool {
        model.state.follows(goal, waiting: model.settings.scheduledGoal, hijri: model.hijri)
    }
}
