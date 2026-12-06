import Foundation
import UserNotifications
import WirdCore

/// Local notifications: the five prayers (with the pages to read after each one) and a gentle
/// evening wird reminder. iOS allows 64 pending notifications, so we schedule 7 days ahead and
/// reschedule whenever the app opens.
@MainActor
final class NotificationScheduler {
    private let center = UNUserNotificationCenter.current()

    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func reschedule(settings: AppSettings, state: WirdState, today: DayKey, hijri: HijriCalendar) async {
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        center.removeAllPendingNotificationRequests()

        let location = settings.effectiveLocation
        let split = WirdPlanner.prayerSplit(WirdPlanner.target(for: state.goal, on: today, pagesReadBefore: state.goalPagesRead),
                                            over: settings.readingSlots)
        var requests: [UNNotificationRequest] = []

        for offset in 0..<7 {
            let day = today.adding(days: offset)
            let inRamadan = hijri.date(for: day).month == HijriDate.ramadan
            guard let times = PrayerCalculator.times(on: day, at: location, method: settings.effectiveMethod,
                                                     hanafiAsr: settings.hanafiAsr, inRamadan: inRamadan) else { continue }
            if settings.prayerReminders {
                for (i, slot) in PrayerSlot.obligatory.enumerated() {
                    guard let time = times.time(slot), time > .now else { continue }
                    let content = UNMutableNotificationContent()
                    content.title = Copy.Prayer.name(slot)
                    content.body = settings.splitAfterPrayers && split[i] > 0
                        ? Copy.Notify.prayerWithPages(slot, pages: split[i])
                        : Copy.Notify.prayer(slot)
                    content.sound = .default
                    content.userInfo = ["open": "reader"]
                    requests.append(request("prayer-\(day)-\(slot.rawValue)", content, at: time, tz: location.timeZone))
                }
            }
            // Evening nudge one hour after Isha, only meaningful if the wird isn't done by then;
            // the app removes today's nudge when the wird is completed.
            let nudge = times.isha.addingTimeInterval(60 * 60)
            if nudge > .now {
                let content = UNMutableNotificationContent()
                content.title = Copy.Notify.wirdTitle
                content.body = Copy.Notify.wirdBody
                content.userInfo = ["open": "reader"]
                requests.append(request("wird-\(day)", content, at: nudge, tz: location.timeZone))
            }
        }
        // A free trial ends: remind the day before (it was promised on the paywall).
        if let ends = settings.trialEndsAt, ends.addingTimeInterval(-24 * 3600) > .now {
            let content = UNMutableNotificationContent()
            content.title = Copy.Notify.trialTitle
            content.body = Copy.Notify.trialBody
            requests.insert(request("trial-reminder", content, at: ends.addingTimeInterval(-24 * 3600), tz: location.timeZone), at: 0)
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
