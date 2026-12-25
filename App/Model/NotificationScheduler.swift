import Foundation
import UserNotifications
import WirdCore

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

/// Local notifications. What goes out when is worked out by `ReminderPlanner` in WirdCore, where it is tested;
/// this only turns the plan into iOS requests, again whenever the app opens or something changes.
@MainActor
final class NotificationScheduler {
    private let center = UNUserNotificationCenter.current()
    private let queue = RebuildQueue()

    func authorization(request: Bool = false) async -> UNAuthorizationStatus {
        let status = await center.notificationSettings().authorizationStatus
        guard request, status == .notDetermined else { return status }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        return await center.notificationSettings().authorizationStatus
    }

    func reschedule(settings: AppSettings, state: WirdState, hijri: HijriCalendar) async {
        // Settings and a completed wird can both trigger this together. The earlier batch finishes
        // first so it cannot put stale reading prompts back after the newer batch removed them.
        await queue.run { [self] in await schedule(settings: settings, state: state, hijri: hijri) }
    }

    private func schedule(settings: AppSettings, state: WirdState, hijri: HijriCalendar) async {
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        center.removeAllPendingNotificationRequests()

        let location = settings.effectiveLocation
        let options = settings.reminderOptions
        let away = location.nameWhenAway(in: .current)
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
                content.body = pages > 0 ? Copy.Notify.prayerWithPages(slot, in: away, pages: pages) : Copy.Notify.prayer(slot, in: away)
                content.sound = planned.quiet ? nil : .default
                if planned.quiet { content.interruptionLevel = .passive }
            case .wird:
                // With a run behind it the evening's reminder says what tonight would end. For a day ahead
                // the run only counts if every day before it is done, so it is never a guess.
                let run = planned.day.map { state.streak(asOf: $0) } ?? 0
                content.title = run >= 2 ? Copy.Notify.runEnds(run) : Copy.Notify.wirdTitle
                content.body = run >= 2 ? Copy.Notify.runEndsBody : Copy.Notify.wirdBody
            case .ramadanEve:
                content.title = Copy.Notify.ramadanEveTitle
                content.body = Copy.Notify.ramadanEveBody
                // It opens on Home, which counts the days: the mushaf is still at the warm-up's page.
                content.userInfo = [:]
            case let .night(number):
                content.title = Copy.LastTen.reminder
                content.body = Copy.Season.lastTenNight(number)
                content.sound = .default
                content.userInfo = [:]
            case .reopen:
                content.title = Copy.appName
                content.body = options.prayerReminders ? Copy.Notify.reopenBody : Copy.Notify.reopenReadingBody
                // Opening the app is all it takes: launch rebuilds the queue.
                content.userInfo = [:]
            }
            requests.append(request(planned.id, content, at: planned.date, tz: location.timeZone))
        }
        for r in requests.prefix(ReminderPlanner.requestCap) { try? await center.add(r) }
    }

    /// The family's khatmah is finished, and this phone learned it with the app out of sight: only whoever read the last
    /// part knew. Without a sound, since iOS lets the app ask at whatever hour it likes.
    func tellFinished(_ house: ReadingCircle) async {
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        let content = UNMutableNotificationContent()
        content.title = house.name
        content.body = Copy.Reader.familyFinished
        content.userInfo = ["open": "family", "house": house.id]
        try? await center.add(UNNotificationRequest(identifier: "finished-\(house.id)-\(house.khatmahsCompleted)", content: content, trigger: nil))
    }

    func cancelTodayNudge(_ today: DayKey) {
        center.removePendingNotificationRequests(withIdentifiers: ["wird-\(today)"])
    }

    private func request(_ id: String, _ content: UNNotificationContent, at date: Date, tz: TimeZone) -> UNNotificationRequest {
        let parts = ReminderPlanner.triggerComponents(for: date, timeZone: tz)
        return UNNotificationRequest(identifier: id, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
    }
}
