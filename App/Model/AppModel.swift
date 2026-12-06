import Foundation
import Observation
import SwiftUI
import WirdCore

/// The app's single source of truth: reading state, settings, today's prayer times and season.
@MainActor
@Observable
final class AppModel {
    let quran = Quran.shared
    let storage: Storage
    let store: StoreService
    let circles: CircleService
    let notifications = NotificationScheduler()

    // Backing values; the computed properties below save on every change.
    private var stateValue: WirdState
    private var settingsValue: AppSettings

    var state: WirdState {
        get { stateValue }
        set {
            guard newValue != stateValue else { return }
            stateValue = newValue
            storage.save(newValue, as: "wird")
        }
    }

    var settings: AppSettings {
        get { settingsValue }
        set {
            guard newValue != settingsValue else { return }
            settingsValue = newValue
            storage.save(newValue, as: "settings")
            refreshDay()
        }
    }

    /// "Now", refreshed every 30 seconds and when the app becomes active. Frozen in demo mode.
    private(set) var now: Date
    private let frozenNow: Date?

    private(set) var today: DayKey
    private(set) var prayerTimes: PrayerTimesDay? = nil
    private(set) var season: Season = .regular

    /// Shown once when today's wird is completed (drives the completion moment).
    var celebration: Celebration? = nil

    enum Celebration: Equatable { case wird, khatmah }

    init(storage: Storage = .live, demo: DemoScenario? = nil) {
        self.storage = storage
        self.store = StoreService()
        let circles = CircleService(storage: storage, demo: demo != nil)
        let start = demo?.now ?? .now
        if let demo {
            circles.circles = demo.circles
            self.stateValue = demo.state
            self.settingsValue = demo.settings
            self.frozenNow = demo.now
        } else {
            self.settingsValue = storage.load(AppSettings.self, from: "settings") ?? AppSettings()
            self.stateValue = storage.load(WirdState.self, from: "wird") ?? AppModel.defaultState()
            self.frozenNow = nil
        }
        self.circles = circles
        self.now = start
        self.today = DayKey(start)
        refreshDay()
    }

    static func defaultState() -> WirdState {
        WirdState(goal: .daily(pages: 5))
    }

    // MARK: Time

    var timeZone: TimeZone { settings.effectiveLocation.timeZone }
    var hijri: HijriCalendar { HijriCalendar(adjustment: settings.hijriAdjustment, timeZone: timeZone) }
    var hijriToday: HijriDate { hijri.date(for: today) }

    func tick() {
        guard frozenNow == nil else { return }
        now = .now
        let newDay = clock.day(for: now)
        if newDay != today { refreshDay() }
    }

    var clock: WirdClock {
        var resetMinute = 0
        if settings.resetRule == .afterFajr {
            let calendarDay = DayKey(now, timeZone: timeZone)
            if let fajr = PrayerCalculator.times(on: calendarDay, at: settings.effectiveLocation, method: settings.effectiveMethod)?.fajr {
                var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
                let c = cal.dateComponents([.hour, .minute], from: fajr)
                resetMinute = c.hour! * 60 + c.minute!
            } else {
                resetMinute = 4 * 60
            }
        }
        return WirdClock(timeZone: timeZone, resetMinute: resetMinute)
    }

    func refreshDay() {
        today = clock.day(for: now)
        let calendarDay = DayKey(now, timeZone: timeZone)
        let ramadanNow = hijri.date(for: calendarDay).month == HijriDate.ramadan
        prayerTimes = PrayerCalculator.times(on: calendarDay, at: settings.effectiveLocation,
                                             method: settings.effectiveMethod, hanafiAsr: settings.hanafiAsr,
                                             inRamadan: ramadanNow)
        let beforeFajr = prayerTimes.map { now < $0.fajr } ?? false
        season = hijri.season(on: calendarDay, beforeFajr: beforeFajr)
        if let scheduled = settings.scheduledGoal, case let .khatmah(_, start, _) = scheduled, today >= start {
            state.setGoal(scheduled, today: today)
            settings.scheduledGoal = nil // re-enters refreshDay once via the setter
            return
        }
        _ = state.record(for: today) // fixes today's target
    }

    // MARK: Today

    var todayRecord: DayRecord {
        state.existingRecord(for: today) ?? DayRecord(target: WirdPlanner.target(for: state.goal, on: today, pagesReadBefore: state.goalPagesRead))
    }

    var pagesReadToday: Int { todayRecord.pages.count }
    var targetToday: Int { todayRecord.target }
    var pagesLeftToday: Int { max(0, targetToday - pagesReadToday) }
    var isWirdDone: Bool { todayRecord.isComplete }
    var streak: Int { state.streak(asOf: today) }

    /// Set when a khatmah has fallen behind (the plan already spread the missed pages).
    var catchUp: CatchUp? {
        guard !state.pausedDays.contains(today) else { return nil }
        return WirdPlanner.catchUp(for: state.goal, on: today,
                                   pagesReadBefore: state.goalPagesRead - todayRecord.pages.count)
    }

    /// Lighter load: finish the khatmah a week later. Nothing already read is lost.
    func moveFinishAWeekLater() {
        guard case let .khatmah(_, _, end) = state.goal else { return }
        state.moveFinish(to: end.adding(days: 7), today: today)
        Analytics.track(.goalSet, ["goal": "khatmah", "moved": "7"])
    }

    /// Pages to read after each prayer, e.g. [4,4,4,4,4].
    var prayerSplit: [Int] { WirdPlanner.prayerSplit(targetToday, over: settings.readingSlots) }

    /// The obligatory prayer that comes next, for the home header.
    var nextPrayer: (slot: PrayerSlot, time: Date)? {
        if let next = prayerTimes?.next(after: now) { return next }
        let tomorrow = DayKey(now, timeZone: timeZone).next
        return PrayerCalculator.times(on: tomorrow, at: settings.effectiveLocation, method: settings.effectiveMethod).map { (.fajr, $0.fajr) }
    }

    var isPremium: Bool { store.hasPlus || settings.cantAffordGranted }

    // MARK: Actions

    func markRead(page: Int) {
        let result = state.markRead(page: page, day: today, at: now)
        switch result {
        case .completedWird:
            celebration = .wird
            notifications.cancelTodayNudge(today)
            Analytics.track(.wirdCompleted, ["pages": "\(targetToday)"])
        case .completedKhatmah:
            celebration = .khatmah
            Analytics.track(.wirdCompleted, ["khatmah": "1"])
        case .counted, .alreadyCounted:
            break
        }
        circles.reportProgress(day: today, pages: pagesReadToday, target: targetToday, streak: streak)
    }

    /// The page the reader shows. Set before switching to the Mushaf tab.
    var readerPage: Int = 1
    /// True while the user is reading: the tab tray steps aside. A tap on the page brings it back.
    var readerFocus = false

    func openReaderAtBookmark() {
        readerPage = state.nextPage
    }

    func rescheduleNotifications() async {
        guard frozenNow == nil else { return }
        await notifications.reschedule(settings: settings, state: state, today: today, hijri: hijri)
        if isWirdDone { notifications.cancelTodayNudge(today) }
    }

    func togglePrayer(_ slot: PrayerSlot) {
        state.togglePrayer(slot, day: today)
    }

    func toggleNightDeed(_ deed: NightDeed) {
        state.toggleNightDeed(deed, day: today)
    }

    func toggleShawwalFast(_ index: Int) {
        state.toggleShawwalFast(index, hijriYear: hijriToday.year)
    }

    func pauseToday() {
        if state.pausedDays.contains(today) { state.pausedDays.remove(today) } else { state.pausedDays.insert(today) }
    }

    func setGoal(_ goal: WirdGoal) {
        state.setGoal(goal, today: today)
        Analytics.track(.goalSet, ["goal": goal.isKhatmah ? "khatmah" : "daily"])
    }

    /// Goal options for onboarding: in or just before Ramadan, khatmahs by the end of Ramadan.
    var ramadanWindow: (start: DayKey, end: DayKey)? {
        guard let r = hijri.currentOrNextRamadan(from: today) else { return nil }
        let start = max(r.start, today)
        return r.start.days(since: today) <= 45 ? (start, r.end) : nil
    }
}
