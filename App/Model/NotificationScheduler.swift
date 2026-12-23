import Foundation
import UserNotifications
import WirdCore

/// Local notifications: the five prayers (with the pages to read after each one) and a gentle
/// evening wird reminder. What goes out when is worked out by `ReminderPlanner` in WirdCore (so it
/// is tested on Linux); this only turns the plan into iOS requests. iOS allows 64 pending
/// notifications, so the nudges cover a week, the prayers as long as the room allows (then one
/// notice asks for the app to be opened), and the plan is rebuilt whenever the app opens.
/// The button on a prayer reminder: «سجّلتُ الصلاة» ticks that prayer without opening the app.
enum ReminderAction {
    static let prayerCategory = "prayer"
    static let logPrayer = "log-prayer"

    static func register() {
        let log = UNNotificationAction(identifier: logPrayer, title: Copy.Notify.logPrayer, options: [],
                                       icon: UNNotificationActionIcon(systemImageName: "checkmark"))
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: prayerCategory, actions: [log], intentIdentifiers: []),
        ])
    }
}

@MainActor
final class NotificationScheduler {
    private let center = UNUserNotificationCenter.current()
    private var revision = 0
    private var scheduleTask: Task<Void, Never>?

    func authorization(request: Bool = false) async -> UNAuthorizationStatus {
        let status = await center.notificationSettings().authorizationStatus
        guard request, status == .notDetermined else { return status }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return await center.notificationSettings().authorizationStatus
    }

    func reschedule(settings: AppSettings, state: WirdState, hijri: HijriCalendar) async {
        // Settings and a completed wird can both trigger this together. Finish the earlier batch
        // first so it cannot put stale reading prompts back after the newer batch removed them.
        // During rapid page turns only the latest waiting snapshot needs a rebuild.
        revision += 1
        let requested = revision
        let previous = scheduleTask
        let task = Task {
            await previous?.value
            guard requested == revision else { return }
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
        let options = settings.reminderOptions
        var requests: [UNNotificationRequest] = []
        // Two days before expiry: ahead of Apple's 24-hour cancellation deadline.
        if settings.trialEnabled, let ends = settings.trialEndsAt, ends.addingTimeInterval(-48 * 3600) > .now {
            let content = UNMutableNotificationContent()
            content.title = Copy.Notify.trialTitle
            content.body = Copy.Notify.trialBody
            requests.append(request("trial-reminder", content, at: ends.addingTimeInterval(-48 * 3600), tz: location.timeZone))
        }
        let budget = ReminderPlanner.requestCap - requests.count
        for planned in ReminderPlanner.plan(options, state: state, hijri: hijri, now: Date(), budget: budget) {
            let content = UNMutableNotificationContent()
            content.userInfo = ["open": "reader"]
            switch planned.kind {
            case let .prayer(slot, pages):
                content.title = Copy.Prayer.name(slot)
                content.categoryIdentifier = ReminderAction.prayerCategory
                // Which prayer of which day, for the button: it may be pressed hours later.
                content.userInfo["slot"] = slot.rawValue
                content.userInfo["day"] = planned.day?.description
                content.body = pages > 0 ? Copy.Notify.prayerWithPages(slot, pages: pages) : Copy.Notify.prayer(slot)
                content.sound = .default
            case .wird:
                // With a run behind it the evening's reminder says what tonight would end. For a day ahead
                // the run only counts if every day before it is done, so it is never a guess.
                let run = planned.day.map { state.streak(asOf: $0) } ?? 0
                content.title = run >= 2 ? Copy.Notify.runEnds(run) : Copy.Notify.wirdTitle
                content.body = run >= 2 ? Copy.Notify.runEndsBody : Copy.Notify.wirdBody
            case let .night(number):
                content.title = Copy.LastTen.reminder
                content.body = Copy.Season.lastTenNight(number)
                content.sound = .default
                content.userInfo = [:]
            case .reopen:
                content.title = Copy.appName
                content.body = Copy.Notify.reopenBody
                // Opening the app is all it takes: launch rebuilds the queue.
                content.userInfo = [:]
            }
            requests.append(request(planned.id, content, at: planned.date, tz: location.timeZone))
        }
        for r in requests.prefix(ReminderPlanner.requestCap) { try? await center.add(r) }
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
