// Three tiny extension targets share this file's ideas; split into separate files per target
// when enabling Phase B (see PhaseB/README.md).

import DeviceActivity
import FamilyControls
import ManagedSettings
import ManagedSettingsUI
import UIKit
import UserNotifications

// MARK: ShieldConfiguration extension: the lock screen people see.

final class ShieldConfig: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { make() }
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { make() }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { make() }

    private func make() -> ShieldConfiguration {
        let p = SharedProgress.load()
        let left = p?.pagesLeft ?? 0
        let emergency = p?.emergencyLeft ?? SharedProgress.emergencyPerDay
        let dawn = UIColor(red: 0.94, green: 0.71, blue: 0.48, alpha: 1)
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.10, green: 0.11, blue: 0.22, alpha: 1),
            icon: UIImage(named: "ShieldIcon"),
            title: .init(text: left > 0 ? "باقي \(left) صفحات من وِردك" : "بعد وِردك", color: .white),
            subtitle: .init(text: "هذا اختيارك، وجوالك يفتح بعد وِردك.", color: UIColor.white.withAlphaComponent(0.75)),
            primaryButtonLabel: .init(text: "فتح المصحف", color: UIColor(red: 0.15, green: 0.09, blue: 0.05, alpha: 1)),
            primaryButtonBackgroundColor: dawn,
            secondaryButtonLabel: emergency > 0 ? .init(text: "طوارئ (\(emergency) متبقية)", color: dawn) : nil)
    }
}

// MARK: ShieldAction extension: what the buttons do.

final class ShieldActionHandler: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }
    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }
    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    private func respond(_ action: ShieldAction, _ done: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            // Extensions can't open the app, so a notification takes the user to the reader.
            let content = UNMutableNotificationContent()
            content.title = "بعد وِردك"
            content.body = "اضغط لفتح المصحف من حيث توقفت."
            content.userInfo = ["open": "reader"]
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "open-reader", content: content, trigger: nil))
            done(.close)
        case .secondaryButtonPressed:
            guard var p = SharedProgress.load(), p.emergencyLeft > 0 else { done(.none); return }
            p.emergencyUsed += 1
            p.emergencyUntil = Date().addingTimeInterval(TimeInterval(SharedProgress.emergencyMinutes * 60))
            p.save()
            ManagedSettingsStore().clearAllSettings()
            // The monitor re-applies shields when the 5 minutes end.
            try? DeviceActivityCenter().startMonitoring(
                .init("emergency"),
                during: DeviceActivitySchedule(
                    intervalStart: Calendar.current.dateComponents([.hour, .minute, .second], from: Date()),
                    intervalEnd: Calendar.current.dateComponents([.hour, .minute, .second], from: p.emergencyUntil!),
                    repeats: false))
            done(.defer)
        @unknown default:
            done(.close)
        }
    }
}

// MARK: DeviceActivityMonitor extension: re-lock at the daily reset and after an emergency unlock.

final class WirdMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        // New wird day: the app writes the selection; we re-apply shields from it.
        if activity == .init("wirdDay"), var p = SharedProgress.load() {
            p.pagesRead = 0
            p.emergencyUsed = 0
            p.emergencyUntil = nil
            p.save()
            reapply()
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity == .init("emergency"), let p = SharedProgress.load(), !p.isDone { reapply() }
    }

    private func reapply() {
        guard let data = UserDefaults(suiteName: SharedProgress.groupID)?.data(forKey: "lockSelection"),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else { return }
        let store = ManagedSettingsStore()
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }
}
