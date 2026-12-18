import Foundation
import UserNotifications
import WirdCore

/// Local notifications: the five prayers (with the pages to read after each one) and a gentle
/// evening wird reminder. iOS allows 64 pending notifications, so we schedule 7 days ahead and
/// reschedule whenever the app opens.
@MainActor
final class NotificationScheduler {
    private let center = UNUserNotificationCenter.current()
    private var scheduleTask: Task<Void, Never>?
    /// A little space after the adhan; Maghrib's shorter prayer gets a shorter delay.
    private static let prayerDelayMinutes: [PrayerSlot: Int] = [.fajr: 20, .dhuhr: 20, .asr: 20, .maghrib: 10, .isha: 20]

    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func reschedule(settings: AppSettings, state: WirdState, today: DayKey, hijri: HijriCalendar) async {
        // Settings and a completed wird can both trigger this together. Finish the earlier batch
        // first so it cannot put stale reading prompts back after the newer batch removed them.
        let previous = scheduleTask
        let task = Task {
            await previous?.value
            await schedule(settings: settings, state: state, today: today, hijri: hijri)
        }
        scheduleTask = task
        await task.value
    }

    private func schedule(settings: AppSettings, state: WirdState, today: DayKey, hijri: HijriCalendar) async {
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }
        center.removeAllPendingNotificationRequests()

        let location = settings.effectiveLocation
        var requests: [UNNotificationRequest] = []

        for offset in 0..<7 {
            let day = today.adding(days: offset)
            let record = state.existingRecord(for: day)
            let target: Int
            if let scheduled = settings.scheduledGoal, case let .khatmah(_, start, _) = scheduled, day >= start {
                target = WirdPlanner.target(for: scheduled, on: day, pagesReadBefore: 0)
            } else {
                let pagesReadBefore = max(0, state.goalPagesRead - (record?.pages.count ?? 0))
                target = record?.target ?? WirdPlanner.target(for: state.goal, on: day, pagesReadBefore: pagesReadBefore)
            }
            let readingNeeded = target > 0 && record?.isComplete != true && !state.pausedDays.contains(day)
            let split = WirdPlanner.prayerSplit(target, over: settings.readingSlots)
            let inRamadan = hijri.date(for: day).month == HijriDate.ramadan
            guard let times = PrayerCalculator.times(on: day, at: location, method: settings.effectiveMethod,
                                                     hanafiAsr: settings.hanafiAsr, inRamadan: inRamadan) else { continue }
            if settings.prayerReminders {
                for (i, slot) in PrayerSlot.obligatory.enumerated() {
                    // A prayer already ticked (by hand or through a pause) needs no reminder.
                    // This day's record owns its five prayers, Isha after midnight included.
                    if record?.prayers.contains(slot) == true { continue }
                    guard let adhan = times.time(slot) else { continue }
                    let time = adhan.addingTimeInterval(TimeInterval((Self.prayerDelayMinutes[slot] ?? 20) * 60))
                    guard time > .now else { continue }
                    let content = UNMutableNotificationContent()
                    content.title = Copy.Prayer.name(slot)
                    content.body = readingNeeded && settings.splitAfterPrayers && split[i] > 0
                        ? Copy.Notify.prayerWithPages(slot, pages: split[i])
                        : Copy.Notify.prayer(slot)
                    content.sound = .default
                    content.userInfo = ["open": "reader"]
                    requests.append(request("prayer-\(day)-\(slot.rawValue)", content, at: time, tz: location.timeZone))
                }
            }
            // Evening nudges are only meaningful on days still waiting for reading.
            let nudge = times.isha.addingTimeInterval(60 * 60)
            if readingNeeded && nudge > .now {
                let content = UNMutableNotificationContent()
                content.title = Copy.Notify.wirdTitle
                content.body = Copy.Notify.wirdBody
                content.userInfo = ["open": "reader"]
                requests.append(request("wird-\(day)", content, at: nudge, tz: location.timeZone))
            }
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
