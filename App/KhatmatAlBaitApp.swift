import BackgroundTasks
import SwiftUI
import UserNotifications
import WirdCore

/// Renews the reminders in the background every couple of days, so the prayers' keep coming for someone who only reads the
/// notifications: they're planned about 12 days ahead. (Reading's stop a week after the app was last opened.) iOS runs it
/// when it sees fit; the last reminder still asks to open the app in case it doesn't. It also asks after the family, and
/// more often while their khatmah nears its end (`soon`), so that everyone hears of it.
enum ReminderRefresh {
    static let identifier = "app.khatmatalbait.ios.reminders"

    static func schedule(soon: Bool) {
        guard ScreenshotMode.screen == nil else { return }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date().addingTimeInterval(soon ? 6 * 3600 : 2 * 86_400)
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// Tapping a prayer/wird reminder opens the mushaf at the bookmark; the news of a finished khatmah, that house.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        ReminderAction.register()
        return true
    }

    /// Ticks a prayer from its reminder's button. Set by the app once its model exists (iOS may
    /// have launched it in the background just for this).
    @MainActor static var logPrayer: ((PrayerSlot, DayKey) async -> Void)?
    /// Asks the app for a page, from a reminder, a widget or Siri. Kept in the model until the
    /// window is there to answer: a tap that launched the app was posted before anything listened.
    @MainActor static var open: ((AppModel.Place, _ house: String?) -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        if response.actionIdentifier == ReminderAction.logPrayer {
            guard let slot = (info["slot"] as? String).flatMap(PrayerSlot.init(rawValue:)),
                  let day = (info["day"] as? String).flatMap(DayKey.init(string:)) else { return }
            await Self.logPrayer?(slot, day)
            return
        }
        switch info["open"] as? String {
        case "reader": await Self.open?(.reader, nil)
        case "family": await Self.open?(.family, info["house"] as? String)
        default: break
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let id = notification.request.identifier
        return ReminderPlanner.showsOverOpenApp(id) ? [.banner, .sound] : ReminderPlanner.waitsInTheList(id) ? [.list] : []
    }
}

@main
struct KhatmatAlBaitApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel

    init() {
        Typo.applyUIKitAppearance()
        if let screen = ScreenshotMode.screen {
            Analytics.enabled = false
            _model = State(initialValue: AppModel(storage: .scratch, demo: DemoScenario.make(for: screen)))
        } else {
            #if DEBUG
            LiveTest.startFresh()
            #endif
            let model = AppModel()
            _model = State(initialValue: model)
            AppDelegate.logPrayer = { slot, day in await model.logPrayer(slot, day: day) }
            AppDelegate.open = { place, house in
                if let house { model.circles.select(house) }
                model.requestedPlace = place
            }
            // Before the first sync, which runs once this is done.
            model.circles.dayEnds = { [weak model] day in model?.clock.sharedEnd(of: day) }
            model.circles.finished = { [weak model] house in model?.tellFinished(house) }
            #if DEBUG
            LiveTest.forget(model)
            #endif
        }
    }

    var body: some Scene {
        WindowGroup {
            Shown(own: model)
                // The app is Arabic-only: always right-to-left, Arabic formatting.
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
                .font(Typo.body)
                .tint(Palette.ink)
        }
        .backgroundTask(.appRefresh(ReminderRefresh.identifier)) {
            await ReminderRefresh.schedule(soon: model.circles.finishIsNear)
            await model.reloadAfterUnlock()
            await model.tick()
            await model.rescheduleNotifications()
            await model.circles.refresh()
            await ReminderRefresh.schedule(soon: model.circles.finishIsNear)     // as the family is now
        }
    }
}

/// The app with its own record; in a copy for trying things out, sometimes with a made-up one (`TestDesk`).
private struct Shown: View {
    let own: AppModel

    var body: some View {
        #if DEBUG || TEST_COPY
        let desk = TestDesk.shared
        Group {
            if desk.changing { PlainPage(dark: false) } else { RootView().environment(desk.model ?? own).id(desk.turn) }
        }
        .sheet(isPresented: Bindable(desk).listed) { TestDeskList().environment(own) }
        #else
        RootView().environment(own)
        #endif
    }
}

/// The record can't be read yet. Before the phone's first unlock that has passed by the time anyone looks; for any
/// other reason the page would stay blank for good, with nothing to read or press.
private struct RecordUnread: View {
    @Environment(AppModel.self) private var model
    @State private var says = false

    var body: some View {
        VStack(spacing: 20) {
            if says {
                Text(Copy.Home.recordUnread).font(Typo.body).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                Button(Copy.Common.retry) { model.reloadAfterUnlock(); model.noteOpened() }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .plainPage()
        .task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { says = true }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .today
    @State private var paywall = false
    @State private var showSettings = false
    @State private var joinCode: String?
    @State private var locator = LocationService()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if model.storageLocked {
                RecordUnread()
            } else if model.settings.onboardingDone {
                tabs
            } else {
                OnboardingFlow(startStep: ScreenshotMode.screen.flatMap(OnboardingFlow.Step.init(screen:)) ?? .welcome,
                               pendingJoinCode: $joinCode)
            }
        }
        .background { PhoneLight().accessibilityHidden(true) }
        // It covers the app by itself: marked modal for VoiceOver, and its ground takes the touches. Switches here
        // (`accessibilityHidden(false)`, `allowsHitTesting(true)`) make iOS 27 answer that nothing in the whole app can
        // be touched, which is what VoiceOver asks.
        .overlay {
            if model.khatmahJustDone {
                KhatmahDoneView(dismiss: { model.closeKhatmahDone() }, goHome: { tab = .today },
                                // One's own, even when the last page was read inside a part for the house.
                                beginAgain: { model.openReaderAtBookmark(); tab = .mushaf })
                    .background { Color.clear.contentShape(Rectangle()).onTapGesture {}.accessibilityHidden(true) }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    .onDisappear {
                        // The marked row may be gone, or Home may now be selected.
                        // Start at the first accessible item of the newly exposed screen.
                        UIAccessibility.post(notification: .screenChanged, argument: nil)
                    }
            }
        }
        .animation(.smooth(duration: 0.55), value: model.khatmahJustDone)
        .overlay {
            // "khatmah-card", "khatmah-card-night": the picture «مشاركة الختمة» sends, on its own. "khatmah-card-family":
            // the family's, "khatmah-card-big" with its second row; "-t1735" shows any of them at that hour.
            if let screen = ScreenshotMode.screen, screen.hasPrefix("khatmah-card") {
                let house = screen.contains("-family") || screen.contains("-big") ? model.circles.current : nil
                KhatmahShareCard(title: house?.name ?? Copy.Circle.cardTitle,
                                 line: house == nil ? Copy.Circle.cardLine : Copy.Circle.cardFamilyLine, date: "٢٧ رمضان ١٤٤٨",
                                 moment: screen.contains("-t") ? model.skyMoment : .still(screen.hasSuffix("-night") ? .isha : .dhuhr),
                                 people: house?.members ?? [])
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray)
            }
        }
        .sheet(isPresented: $paywall) { PaywallView().plusSheet() }
        .onChange(of: Smoothness.Hand.shared.plus) { _, open in paywall = open }
        .onAppear(perform: applyScreenshotRoute)
        // The family path ends in the house (create it, or join with a code).
        .onChange(of: model.settings.onboardingDone) { _, done in
            if done, model.settings.pendingIntent != nil || joinCode != nil { tab = .circle }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { ReminderRefresh.schedule(soon: model.circles.finishIsNear) }
            if phase != .active { model.retrySaves() }
            if phase == .active {
                model.reloadAfterUnlock()
                tick()
                model.noteOpened()
                followPhone()
                Task {
                    await model.updateNotificationPermission()
                    await model.rescheduleNotifications()
                }
                Task { await model.circles.refresh() }
                // A subscription can end, or begin on another phone, while the app is away.
                Task { await model.store.refreshEntitlements() }
                Task { await model.confirmLock() }
            }
        }
        .task { await model.updateNotificationPermission() }
        .task { await model.store.load() }
        // The clock runs on its own: a slow App Store answer must not hold "now" at launch time.
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                tick()
            }
        }
        // Midnight, a time-zone or daylight-saving change, or a clock edit: catch up at once.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            tick()
            if scenePhase == .active { followPhone() }
        }
        // A run started before the phone's first unlock reads its files once it's unlocked.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
            model.reloadAfterUnlock()
        }
        .onChange(of: model.requestedPlace, initial: true) { _, _ in goToRequestedPlace() }
        .onChange(of: model.storageLocked) { _, _ in goToRequestedPlace() }
        .onOpenURL { url in
            // From a widget: khatmatalbait://read opens the mushaf where you stopped, //today Home.
            if let place = url.host.flatMap(AppModel.Place.init(rawValue:)) {
                model.requestedPlace = place
                return
            }
            // khatmatalbait://join/K7Q2MXAF, from an invitation or the button on its page (docs/join.html)
            if url.host == "join", let code = url.pathComponents.last, code.count >= 4 {
                guard model.settings.onboardingDone else { joinCode = code; return }
                // With a sheet left open, the form waited unseen under it and the invitation seemed to do nothing.
                closeWhatIsOpen()
                tab = .circle
                Task {
                    // Once that has gone, however long it takes: a sheet asked for while another leaves never comes.
                    for _ in 0..<40 {
                        try? await Task.sleep(for: .milliseconds(100))
                        if !somethingIsOpen { break }
                    }
                    try? await Task.sleep(for: .milliseconds(200))
                    joinCode = code
                }
            }
        }
    }

    /// The minute moves on. At Maghrib, and at sunrise, everything turns together (`Dissolve`), whether the app is open at
    /// that minute or comes back to it. Not over the mushaf, which has its own light: the old lines would lie over the
    /// moving ones.
    private func tick() {
        if model.isAboutToTurn, tab != .mushaf || model.khatmahJustDone { Dissolve.over { model.tick() } } else { model.tick() }
    }

    /// Opened in another time zone, with a city the phone had found for itself: it is found again, without a question.
    /// Not found (no permission, no connection), all stays as it was, Home's card and the city's name in the reminders,
    /// and the next opening looks again.
    private func followPhone() {
        guard ScreenshotMode.screen == nil, model.settings.onboardingDone, !model.storageLocked,
              let city = model.settings.cityLeftBehind(in: .current) else { return }
        locator.locate(asking: false) { fix in model.settings.follow(fix, from: city) }
    }

    /// The page a reminder, a widget or Siri asked for, once there is an app to show it in: not over
    /// setup, nor while the files are still locked.
    private func goToRequestedPlace() {
        guard let place = model.requestedPlace, !model.storageLocked else { return }
        model.requestedPlace = nil
        guard model.settings.onboardingDone else { return }
        closeWhatIsOpen()
        if place == .reader { model.openReaderAtBookmark() }
        tab = switch place { case .reader: .mushaf; case .today: .today; case .family: .circle }
    }

    /// Whatever is open would stay over the page asked for: the record, the pause, the mushaf's index, any sheet on
    /// any tab.
    private func closeWhatIsOpen() {
        for root in Self.roots { root.dismiss(animated: false) }
        showSettings = false
        paywall = false
    }

    private static var roots: [UIViewController] {
        UIApplication.shared.windowScenes.compactMap { $0.keyWindow?.rootViewController }
    }

    private var somethingIsOpen: Bool { Self.roots.contains { $0.presentedViewController != nil } }

    private var tabs: some View {
        // Apple's tab bar, floating on glass (GLASS.md): home, lock, family, then the mushaf at the far end.
        return TabView(selection: $tab) {
            HomeView(showReader: { tab = .mushaf },
                     openSettings: { showSettings = true },
                     openFamily: { tab = .circle })
                .modifier(KeepsItsLight(tab: .today))
                .tabItem { TabLabel(tab: .today, selected: tab == .today) }
                .tag(AppTab.today)
            #if LOCK
            if FeatureFlags.lock {
                LockView(openReader: { model.openReaderAtBookmark(); tab = .mushaf })
                    .modifier(KeepsItsLight(tab: .lock))
                    .tabItem { TabLabel(tab: .lock, selected: tab == .lock) }
                    .tag(AppTab.lock)
            }
            #endif
            CircleView(pendingJoinCode: $joinCode, openReaderAt: { page in model.openReader(at: page); tab = .mushaf })
                .modifier(KeepsItsLight(tab: .circle))
                .tabItem { TabLabel(tab: .circle, selected: tab == .circle) }
                .tag(AppTab.circle)
            ReaderView(openFamily: {
                // Back to the house the open part belongs to; leaving the mushaf closes the part. A house made offline
                // may have its real id by now.
                if let id = model.readerPart?.circleID { model.circles.select(model.circles.resolvedID(id)) }
                tab = .circle
            })
                .modifier(KeepsItsLight(tab: .mushaf))
                .tabItem { TabLabel(tab: .mushaf, selected: tab == .mushaf) }
                .tag(AppTab.mushaf)
        }
        .tint(Palette.ink)
        .sensoryFeedback(.selection, trigger: tab)
        .sheet(isPresented: $showSettings) { SettingsView().paperSheet() }
        .onChange(of: tab) { previous, now in
            if previous == .mushaf, model.readerPart != nil { model.openReaderAtBookmark() }
            // Its family card: while reading, the houses aren't asked for at each page.
            if now == .today { Task { await model.circles.refreshIfOld() } }
        }
        // The finished khatmah's page has Home's light, whatever the mushaf's under it: over a paper mushaf at night the
        // clock stood dark on its night sky.
        .background { WindowLight(tab: model.khatmahJustDone ? .today : tab) }
    }

    /// Screenshot mode only: a sheet asked for during the first layout (Home measures its cards then) was sometimes
    /// dropped on the CI runner, so it opens a moment later.
    private func presentLater(_ show: @escaping () -> Void) {
        Task {
            try? await Task.sleep(for: .milliseconds(1800))
            show()
        }
    }

    private func applyScreenshotRoute() {
        guard let screen = ScreenshotMode.screen else { return }
        #if DEBUG || TEST_COPY
        // Back from a page tried by hand, the list is what opens, not again the screen the app was launched on.
        if TestDesk.shared.turn > 0, TestDesk.screen == nil { return }
        #endif
        switch screen {
        case "reader-family", "reader-family-moved", "reader-family-finished":
            if let house = model.circles.circles.first {
                model.openReader(at: model.prepareFamilyReading(juz: 4, in: house))
                tab = .mushaf
                // While the part is open: "-moved", someone joined and part ٤ went to them;
                // "-finished", the household's last part was read and the next round began.
                if screen == "reader-family-moved", let j = house.khatmah.firstIndex(where: { $0.juz == 4 }) {
                    model.circles.circles[0].khatmah[j].memberID = "m2"
                } else if screen == "reader-family-finished" {
                    model.circles.circles[0].khatmahsCompleted += 1
                    for j in house.khatmah.indices { model.circles.circles[0].khatmah[j].done = false }
                }
            }
        case "reader-friday": model.openReader(at: 296); tab = .mushaf      // al-Kahf, read to its end
        case "reader-sura": model.openReader(at: 562); tab = .mushaf      // start of Al-Mulk, nothing read yet
        case "reader-long":      // 2:282, the longest verse of all; the demo has read it, so it is read again
            model.readAgain(sura: 2)
            model.openReader(at: 48); tab = .mushaf
        case "reader-long-next":      // the same, read up to there: the first verse of the page
            model.readAgain(sura: 2)
            for page in 2...47 { model.markVerses(model.quran.verses(onPage: page), on: page) }
            model.openReader(at: 48); tab = .mushaf
        case let s where s.hasPrefix("reader-pages-p"):      // "reader-pages-p446": that page of the mushaf, for its marks
            model.openReader(at: Int(s.dropFirst(14)) ?? 1); tab = .mushaf
        case "reader-suradone": model.openReader(at: 1); tab = .mushaf      // al-Fatiha, read
        case let s where s.hasPrefix("smooth"):
            Task { await Smoothness(model: model) { tab = $0 }.run() }
        case let s where s.contains("-turned"):
            // The theme changed while the mushaf is up ("reader-turned", "reader-pages-turned", or with its settings
            // open, "reader-settings-turned").
            model.look.theme = .paper
            model.openReaderAtBookmark(); tab = .mushaf
            presentLater { Dissolve.over { model.look.theme = .night } }
        // The others, at the bookmark. "reader-mid": the words halfway under the card; "-focus": without it.
        case let s where s.hasPrefix("reader"): model.openReaderAtBookmark(); tab = .mushaf
        case "home-moved": model.moveFinishAWeekLater()
        case let s where s.hasPrefix("circle") || s.hasPrefix("juz"): tab = .circle
        #if LOCK
        case let s where s.hasPrefix("lock"): tab = .lock
        #endif
        case let s where s.hasPrefix("settings"): presentLater { showSettings = true }
        case let s where s.hasPrefix("paywall"): presentLater { paywall = true }
        case let s where s.hasPrefix("completion-khatmah"): model.khatmahJustDone = true
        default: tab = .today
        }
        if screen.hasSuffix("-pulled") || screen.contains("-foot") || screen.contains("-mid") || screen.contains("-focus") {
            Task {
                try? await Task.sleep(for: .milliseconds(2300))
                await Smoothness.place(screen)
            }
        }
        // Sheets open 1.8 s after this and take about half a second more to settle.
        Task {
            try? await Task.sleep(for: .milliseconds(3000))
            ScreenshotMode.markReady()
            ScreenshotMode.watchForStalls()
            if screen.contains("-busy") { ScreenshotMode.standStill() }
        }
    }
}
