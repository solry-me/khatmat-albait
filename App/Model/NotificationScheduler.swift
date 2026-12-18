import Foundation
import UserNotifications
import WirdCore

/// Local notifications: the five prayers (with the pages to read after each one) and a gentle
/// evening wird reminder. What goes out when is worked out by `ReminderPlanner` in WirdCore (so it
/// is tested on Linux); this only turns the plan into iOS requests. iOS allows 64 pending
/// notifications, so the plan covers a week and is rebuilt whenever the app opens.
@MainActor
final class NotificationScheduler {
    private let center = UNUserNotificationCenter.current()
    private var scheduleTask: Task<Void, Never>?

    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func reschedule(settings: AppSettings, state: WirdState, hijri: HijriCalendar) async {
        // Settings and a completed wird can both trigger this together. Finish the earlier batch
        // first so it cannot put stale reading prompts back after the newer batch removed them.
        let previous = scheduleTask
        let task = Task {
            await previous?.value
            await schedule(settings: settings, state: state, hijri: hijri)
        }
        scheduleTask = task
        await task.value
    }

    private func schedule(settings: AppSettings, state: WirdState, hijri: HijriCalendar) async {
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        center.removeAllPendingNotificationRequests()

        let location = settings.effectiveLocation
        let options = ReminderOptions(location: location, method: settings.effectiveMethod,
                                      hanafiAsr: settings.hanafiAsr, prayerReminders: settings.prayerReminders,
                                      splitAfterPrayers: settings.splitAfterPrayers, readingSlots: settings.readingSlots,
                                      scheduledGoal: settings.scheduledGoal, resetsAtFajr: settings.resetRule == .afterFajr)
        var requests: [UNNotificationRequest] = []
        for planned in ReminderPlanner.plan(options, state: state, hijri: hijri, now: Date()) {
            let content = UNMutableNotificationContent()
            switch planned.kind {
            case let .prayer(slot, pages):
                content.title = Copy.Prayer.name(slot)
                content.body = pages > 0 ? Copy.Notify.prayerWithPages(slot, pages: pages) : Copy.Notify.prayer(slot)
                content.sound = .default
            case .wird:
                content.title = Copy.Notify.wirdTitle
                content.body = Copy.Notify.wirdBody
            }
            content.userInfo = ["open": "reader"]
            requests.append(request(planned.id, content, at: planned.date, tz: location.timeZone))
        }
        // Two days before expiry: ahead of Apple's 24-hour cancellation deadline.
        if let ends = settings.trialEndsAt, ends.addingTimeInterval(-48 * 3600) > .now {
            let content = UNMutableNotificationContent()
            content.title = Copy.Notify.trialTitle
            content.body = Copy.Notify.trialBody
            requests.insert(request("trial-reminder", content, at: ends.addingTimeInterval(-48 * 3600), tz: location.timeZone), at: 0)
        }
        for r in requests.prefix(60) { try? await center.add(r) }
    }

    func cancelTodayNudge(_ today: DayKey) {
        center.removePendingNotificationRequests(withIdentifiers: ["wird-\(today)"])
    }

    private func request(_ id: String, _ content: UNNotificationContent, at date: Date, tz: TimeZone) -> UNNotificationRequest {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.timeZone = tz
        return UNNotificationRequest(identifier: id, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
    }
}
