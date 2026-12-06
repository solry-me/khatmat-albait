import SwiftUI
import UserNotifications
import WirdCore

extension Notification.Name {
    static let openReader = Notification.Name("openReader")
}

/// Tapping a prayer/wird reminder opens the mushaf at the bookmark.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.notification.request.content.userInfo["open"] as? String == "reader" {
            await MainActor.run { NotificationCenter.default.post(name: .openReader, object: nil) }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

@main
struct BaadWirdakApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel

    init() {
        Typo.applyUIKitAppearance()
        if let screen = ScreenshotMode.screen {
            Analytics.enabled = false
            _model = State(initialValue: AppModel(storage: .scratch, demo: DemoScenario.make(for: screen)))
        } else {
            _model = State(initialValue: AppModel())
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                // The app is Arabic-only: always right-to-left, Arabic formatting.
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
                .font(Typo.body)
                .tint(Palette.ink)
        }
    }
}

enum AppTab: Hashable { case today, mushaf, circle, settings }

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .today
    @State private var paywall = false
    @State private var joinCode: String?

    var body: some View {
        Group {
            if model.settings.onboardingDone {
                tabs
            } else {
                OnboardingFlow(startStep: ScreenshotMode.screen.flatMap(OnboardingFlow.Step.init(screen:)) ?? .welcome)
            }
        }
        .overlay {
            if let kind = model.celebration {
                CompletionView(kind: kind) { model.celebration = nil }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: model.celebration)
        .sheet(isPresented: $paywall) { PaywallView() }
        .onAppear(perform: applyScreenshotRoute)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.tick(); Task { await model.rescheduleNotifications() } }
        }
        .task {
            await model.store.load()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                model.tick()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openReader)) { _ in
            model.openReaderAtBookmark()
            tab = .mushaf
        }
        .onOpenURL { url in
            // baadwirdak://join/K7Q2MX
            if url.host == "join", let code = url.pathComponents.last, code.count >= 4 {
                joinCode = code
                tab = .circle
            }
        }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            HomeView(openReader: { model.openReaderAtBookmark(); tab = .mushaf }, openCircle: { tab = .circle })
                .tabItem { Label(Copy.Home.title, systemImage: "sun.horizon") }
                .tag(AppTab.today)
            ReaderView()
                .tabItem { Label("المصحف", systemImage: "book.closed") }
                .tag(AppTab.mushaf)
            CircleView(pendingJoinCode: $joinCode)
                .tabItem { Label(Copy.Circle.title, systemImage: "house") }
                .tag(AppTab.circle)
            SettingsView()
                .tabItem { Label(Copy.Settings.title, systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
    }

    private func applyScreenshotRoute() {
        guard let screen = ScreenshotMode.screen else { return }
        switch screen {
        case "reader", "reader-dark": model.openReaderAtBookmark(); tab = .mushaf
        case "circle", "circle-empty": tab = .circle
        case "settings": tab = .settings
        case "paywall": paywall = true
        case "completion": model.celebration = .wird
        default: tab = .today
        }
    }
}
