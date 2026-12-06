import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// The lock, from the app's side. Phone calls are never shielded (the Phone app can't be picked),
/// and chat apps are off the list unless the user adds them.
@MainActor
final class LockController: ObservableObject {
    @Published var selection = FamilyActivitySelection()
    @Published private(set) var authorized = false

    private let store = ManagedSettingsStore()
    private let center = DeviceActivityCenter()
    private let selectionKey = "lockSelection"

    init() {
        if let data = UserDefaults(suiteName: SharedProgress.groupID)?.data(forKey: selectionKey),
           let saved = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
            selection = saved
        }
        authorized = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    func requestAuthorization() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            authorized = AuthorizationCenter.shared.authorizationStatus == .approved
        } catch {
            authorized = false
        }
    }

    func saveSelection() {
        if let data = try? JSONEncoder().encode(selection) {
            UserDefaults(suiteName: SharedProgress.groupID)?.set(data, forKey: selectionKey)
        }
    }

    /// Call whenever progress changes. Shields stay until today's wird is done.
    func update(progress: SharedProgress, enabled: Bool, paused: Bool) {
        progress.save()
        guard enabled, !paused, !progress.isDone else { clear(); return }
        if let until = progress.emergencyUntil, until > Date() { clear(); return }
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }

    func clear() {
        store.clearAllSettings()
    }

    /// Re-locks every day at the reset time (after Fajr by default) via the monitor extension.
    func scheduleDailyReset(hour: Int, minute: Int) {
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: hour, minute: minute),
            intervalEnd: DateComponents(hour: (hour + 23) % 24, minute: 59),
            repeats: true)
        try? center.startMonitoring(.init("wirdDay"), during: schedule)
    }
}
