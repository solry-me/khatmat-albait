import Foundation
import Observation
import SwiftUI
import UserNotifications
import WidgetKit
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
    /// The Screen Time lock (live only when entitled and not in a screenshot demo).
    let lock: LockController

    // Backing values; the computed properties below save on every change.
    private var stateValue: WirdState
    private var settingsValue: AppSettings

    var state: WirdState {
        get { stateValue }
        set {
            guard newValue != stateValue else { return }
            stateValue = newValue
            storage.save(newValue, as: "wird")
            noteUnsaved()
        }
    }

    /// Verses marked read (a swipe on a verse card) in the current khatmah. Kept in its own file
    /// so older saved state still loads. A page counts toward today once all its verses are read.
    private var readVersesValue: Set<VerseRef>
    var readVerses: Set<VerseRef> {
        get { readVersesValue }
        set {
            guard newValue != readVersesValue else { return }
            readVersesValue = newValue
            if frozenNow == nil { storage.save(newValue, as: "verses") }
            noteUnsaved()
        }
    }

    var settings: AppSettings {
        get { settingsValue }
        set {
            guard newValue != settingsValue else { return }
            if newValue.cantAffordGranted && !settingsValue.cantAffordGranted { circles.upgradeOwnedCircles() }
            let trialChanged = newValue.trialEnabled != settingsValue.trialEnabled
            let oldOptions = settingsValue.reminderOptions
            let old = hijri
            settingsValue = newValue
            settingsValue.location = newValue.location?.roundedForStorage
            if lookValue != newValue.readerLook { lookValue = newValue.readerLook }
            let calendarChanged = old.adjustment != hijri.adjustment || old.ramadanLength != hijri.ramadanLength
            let rebuild = trialChanged || oldOptions != newValue.reminderOptions || calendarChanged
            if rebuild { now = frozenNow ?? .now }
            if calendarChanged {
                moonChangedAt = nil
                // The plan's dates move, so a pending «تراجُع» no longer matches it (r34).
                finishMovedAt = nil
                postponedGoal = nil
                // Do this before refreshDay can activate a plan on its old start date.
                settingsValue.scheduledGoal = newValue.scheduledGoal?.adjustedRamadan(from: old, to: hijri, pending: true)
                state.adjustRamadan(from: old, to: hijri, today: clock.day(for: now))
            }
            // After the record: these forget the khatmah waiting for 1 Ramadan once it has started it.
            storage.save(settingsValue, as: "settings", after: "wird")
            noteUnsaved()
            if rebuild {
                refreshAndReschedule()
            } else {
                refreshDay()
            }
        }
    }

    /// How the mushaf looks. Kept in the settings, but watched on its own: as one of them, a new theme or each
    /// step of the text size worked out the prayer times, the plan and the widgets again, told the family's
    /// server, wrote the files, and redrew every tab (owner, 24 Dec 2026: "changing the theme causes very high
    /// drop frames").
    private var lookValue: AppSettings.ReaderLook
    var look: AppSettings.ReaderLook {
        get { lookValue }
        set {
            guard newValue != lookValue else { return }
            lookValue = newValue
            // Written past the observation, on purpose: whoever watches the settings has nothing to do.
            _settingsValue.readerLook = newValue
            // Once the slider rests, not at every step; leaving the app saves at once (`retrySaves`).
            lookSave?.cancel()
            lookSave = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(600))
                if !Task.isCancelled { self?.saveLook() }
            }
        }
    }
    @ObservationIgnored private var lookSave: Task<Void, Never>?

    private func saveLook() {
        lookSave?.cancel()
        lookSave = nil
        storage.save(settingsValue, as: "settings", after: "wird")
        noteUnsaved()
    }

    /// What was read or chosen couldn't be saved (the phone is full): Home says so until a retry works.
    private(set) var saveFailed = false

    /// Tries again what the disk refused: every tick, and when the app is left, as iOS may close it then.
    func retrySaves() {
        if lookSave != nil { saveLook() }
        storage.retryUnsaved()
        noteUnsaved()
    }

    private func noteUnsaved() {
        if saveFailed != storage.hasUnsaved { saveFailed = storage.hasUnsaved }
    }

    /// "Now", refreshed every 30 seconds and when the app becomes active. Frozen in demo mode.
    private(set) var now: Date
    private let frozenNow: Date?

    private(set) var today: DayKey
    private(set) var prayerTimes: PrayerTimesDay? = nil
    private(set) var season: Season = .regular
    private var refreshedCalendarDay: DayKey?
    private var refreshedBeforeFajr = false
    private var previousPrayerTimes: PrayerTimesDay?

    /// The whole mushaf has just been finished: its own page (`KhatmahDoneView`) is up. A day's reading done
    /// has none: whoever wants to read on just does, and the reader's card says it (owner, 24 Dec 2026).
    var khatmahJustDone = false

    init(storage: Storage = .live, demo: DemoScenario? = nil) {
        self.storage = storage
        self.store = StoreService()
        let circles = CircleService(storage: storage, demo: demo != nil)
        let start = demo?.now ?? .now
        if let demo {
            circles.circles = demo.circles
            self.stateValue = demo.state
            self.settingsValue = demo.settings
            self.lookValue = demo.settings.readerLook
            self.frozenNow = demo.now
            // Demo: every page read so far, plus the first verses of the page being read now.
            let quran = Quran.shared
            var verses = Set(demo.state.days.values.flatMap(\.pages).flatMap { quran.verses(onPage: $0) })
            verses.formUnion(quran.verses(onPage: demo.state.nextPage).prefix(3))
            self.readVersesValue = verses
        } else {
            var saved = storage.load(AppSettings.self, from: "settings") ?? AppSettings()
            // Old saves can predate the deviceDerived flag.
            if let location = saved.location, location != location.roundedForStorage {
                saved.location = location.roundedForStorage
                storage.save(saved, as: "settings")
            }
            self.settingsValue = saved
            self.lookValue = saved.readerLook
            self.stateValue = storage.load(WirdState.self, from: "wird") ?? AppModel.defaultState()
            self.readVersesValue = storage.load(Set<VerseRef>.self, from: "verses") ?? []
            self.storageLocked = storage.hasBlocked
            self.frozenNow = nil
        }
        self.circles = circles
        self.lock = LockController(live: FeatureFlags.lockEntitled && demo == nil)
        self.now = start
        self.today = DayKey(start)
        if demo == nil {
            // Repair old saved dates before the first activation check.
            if case .khatmah(_, _, _, nil) = state.goal {
                state.adjustRamadan(from: hijri, to: hijri, today: clock.day(for: start))
            }
            if let pending = settings.scheduledGoal, case .khatmah(_, _, _, nil) = pending {
                settings.scheduledGoal = pending.adjustedRamadan(from: hijri, to: hijri, pending: true)
            }
        }
        refreshDay()
        if demo == nil, !storage.hasBlocked { tickHeldPrayers() }
        if demo == nil, let pause = settings.activePause { beginCountdown(pause) }
        store.onTrialChanged = { [weak self] ends in
            guard let self, self.frozenNow == nil else { return }
            if self.settings.trialReminders == nil { self.settings.trialReminders = self.settings.trialEnabled }
            self.settings.trialEndsAt = ends
            await self.rescheduleNotifications()
            if self.isPremium { self.circles.upgradeOwnedCircles() }
        }
    }

    static func defaultState() -> WirdState {
        WirdState(goal: .daily(pages: 5))
    }

    // MARK: Time

    var timeZone: TimeZone { settings.effectiveLocation.timeZone }
    var hijri: HijriCalendar { settings.hijri }
    /// The painted face the user picked for themselves; nil until they do.
    var myFace: AvatarKind? { settings.avatar.flatMap(AvatarKind.init(rawValue:)) }
    /// One face everywhere: here, and in each of the user's houses.
    func chooseFace(_ face: AvatarKind?) {
        settings.avatar = face?.rawValue
        circles.setAvatar(face?.rawValue)
    }
    var civilToday: DayKey { DayKey(now, timeZone: timeZone) }
    var hijriToday: HijriDate { hijri.date(for: civilToday) }

    func tick() {
        lock.refresh()
        guard frozenNow == nil else { return }
        retrySaves()
        // A short unlock that ran out while the app was open: lock again.
        if !syncClock(), let until = lock.progress.emergencyUntil, until <= now { syncLock() }
        // Timeout opens the apps; only "I've prayed" ticks the prayer.
        expirePauseIfNeeded()
    }

    /// Brings `now`, and the day, prayer and season that hang on it, up to the real time. Every
    /// action that records something calls this first: the 30-second tick alone leaves a window
    /// just after Fajr or midnight in which a tap would be filed under the previous prayer or day.
    /// Returns true when a boundary was crossed (the day was refreshed).
    @discardableResult
    private func syncClock() -> Bool {
        guard frozenNow == nil else { return false }
        now = .now
        let newDay = clock.day(for: now)
        let calendarDay = DayKey(now, timeZone: timeZone)
        let beforeFajr = prayerTimes.map { now < $0.fajr } ?? false
        guard newDay != today || calendarDay != refreshedCalendarDay || beforeFajr != refreshedBeforeFajr else { return false }
        refreshDay()
        Task { await rescheduleNotifications() }
        return true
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
        previousPrayerTimes = PrayerCalculator.times(on: calendarDay.previous, at: settings.effectiveLocation,
                                                      method: settings.effectiveMethod, hanafiAsr: settings.hanafiAsr,
                                                      inRamadan: hijri.date(for: calendarDay.previous).month == HijriDate.ramadan)
        let beforeFajr = prayerTimes.map { now < $0.fajr } ?? false
        refreshedCalendarDay = calendarDay
        refreshedBeforeFajr = beforeFajr
        season = hijri.season(on: calendarDay, beforeFajr: beforeFajr)
        if let scheduled = settings.scheduledGoal, case let .khatmah(_, start, _, _) = scheduled, today >= start {
            // 1 Ramadan: a new khatmah from the first page, whatever the warm-up covered. Only once:
            // the plan can still be waiting in settings that couldn't be saved that day.
            if !state.hasStarted(scheduled) {
                // The marks first: closed between the saves, the next launch starts it again.
                readVerses = []
                state.startFreshRound()
                state.setGoal(scheduled, today: today)
                // An open reader jumps to al-Fatiha with the bookmark, so a turn away from the warm-up
                // page it was showing can't credit that page to Ramadan (r34).
                readerPart = nil
                readerPage = state.nextPage
                readerJump += 1
            }
            settings.scheduledGoal = nil // re-enters refreshDay once via the setter
            return
        }
        _ = state.record(for: today) // fixes today's target
        circles.reportProgress(day: today, pages: pagesReadToday, target: state.pausedDays.contains(today) ? 0 : targetToday, streak: 0)
        syncLock()
        syncWidgets()
    }

    // MARK: Widgets

    /// Leaves today's reading and the coming days for the widgets, and redraws them when any of it
    /// changed. Never from a demo, nor from the empty defaults of a run whose files are still locked.
    func syncWidgets() {
        guard frozenNow == nil, !storage.hasBlocked, settings.onboardingDone else { return }
        if widgetSnapshot.save(to: SharedProgress.defaults) { WidgetCenter.shared.reloadAllTimelines() }
    }

    var widgetSnapshot: WidgetSnapshot {
        var upcoming: [DayKey: Int] = [:]
        for offset in 1...14 {
            let day = today.adding(days: offset)
            upcoming[day] = state.plannedTarget(on: day, scheduled: settings.scheduledGoal)
        }
        var waiting: WidgetSnapshot.Waiting?
        if let scheduled = settings.scheduledGoal, case let .khatmah(_, start, _, _) = scheduled {
            waiting = WidgetSnapshot.Waiting(start: start, place: quran.headerSura(ofPage: 1).name)
        }
        return WidgetSnapshot(day: today, target: targetToday,
                              // A day finished keeps its finish, however the target moved since.
                              pagesRead: isWirdDone ? max(pagesReadToday, targetToday) : pagesReadToday,
                              paused: isPausedToday, upcoming: upcoming,
                              location: settings.effectiveLocation, method: settings.effectiveMethod,
                              hanafiAsr: settings.hanafiAsr, resetsAtFajr: settings.resetRule == .afterFajr,
                              hijriAdjustment: settings.hijriAdjustment, ramadanLength: settings.ramadanLength ?? [:],
                              prayerDay: prayerDay, prayed: prayersPrayed,
                              place: quran.headerSura(ofPage: state.nextPage).name, waiting: waiting)
    }

    // MARK: Lock

    /// Shares today's reading with the lock and puts the shields up or down to match.
    func syncLock() {
        guard FeatureFlags.lock else { return }
        // The daily schedule stays on whenever the lock is: switching it off on a day with nothing
        // to read, or on Eid, left a phone that stayed closed afterwards without its lock (r34 #4).
        // A day with no target shields nothing anyway, and the days of Eid are passed to the
        // extension as quiet intervals.
        lock.sync(day: today, pagesRead: isWirdDone ? max(pagesReadToday, targetToday) : pagesReadToday,
                  target: targetToday, on: settings.lockEnabled, paused: state.pausedDays.contains(today),
                  quiet: eidQuiet, upcoming: upcomingTargets, emergencyPerDay: isPremium ? 3 : 2,
                  resetLocal: resetOnDeviceClock)
    }

    /// The plan's target for each of the next seven days, as if nothing more were read, for the
    /// lock's monitor to start those days with when the app isn't opened (r42 #3).
    private var upcomingTargets: [String: Int] {
        var targets: [String: Int] = [:]
        for offset in 1...7 {
            let day = today.adding(days: offset)
            // The khatmah waiting for 1 Ramadan included: a phone left closed over the month's
            // start locked with the warm-up's five pages.
            targets[day.description] = state.plannedTarget(on: day, scheduled: settings.scheduledGoal)
        }
        return targets
    }

    /// No lock on the days of Eid (1–3 Shawwal), whatever the plan: leftover Ramadan pages, or a
    /// finish date chosen on Eid morning, don't shut a family's apps on Eid (r33, the lead's call).
    /// Reading still counts. From reset to reset: the chosen sighting's three days, or, before
    /// anyone chose, every day Eid could be (Ramadan of 29 or 30 days: four days, so a phone left
    /// closed never locks on Eid morning; the 30th of Ramadan goes unlocked if it comes).
    /// Inside the days of Eid now, on the app's clock (the lock card says so).
    var inEidQuiet: Bool { eidQuiet.contains { $0.contains(now) } }

    var eidQuiet: [DateInterval] {
        let year = hijri.eidYear(on: civilToday)
        // Known once chosen, or once the 29th's evening has passed and the app is open on the day
        // after: then the app's own calendar decides (a choice equal to the computed length isn't
        // stored, so most years were still "unsighted" and left Ramadan 30 or 4 Shawwal open; r42).
        let start = hijri.ramadan(ofHijriYear: year)?.start
        let known = settings.ramadanLength?[year] != nil || start.map { today >= $0.adding(days: 29) } == true
        guard let days = hijri.eidDays(year: year, sighted: known) else { return [] }
        return [DateInterval(start: clock.start(of: days.lowerBound), end: clock.start(of: days.upperBound.adding(days: 1)))]
    }

    /// The daily reset (after Fajr, or midnight) as hour and minute on the device's own clock,
    /// which is what Screen Time schedules use.
    private var resetOnDeviceClock: (hour: Int, minute: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let reset = cal.date(bySettingHour: clock.resetMinute / 60, minute: clock.resetMinute % 60,
                             second: 0, of: now)!
        let c = Calendar.current.dateComponents([.hour, .minute], from: reset)
        return (c.hour ?? 4, c.minute ?? 0)
    }

    // MARK: Today

    var todayRecord: DayRecord {
        state.existingRecord(for: today) ?? DayRecord(target: WirdPlanner.target(for: state.goal, on: today, pagesReadBefore: state.goalPagesCovered))
    }

    var pagesReadToday: Int { todayRecord.pages.count }
    var targetToday: Int { todayRecord.target }
    /// The goal the reader shows: none on a paused day, which Home already calls a rest (r31).
    var shownTargetToday: Int { state.pausedDays.contains(today) ? 0 : targetToday }
    var isPausedToday: Bool { state.pausedDays.contains(today) }
    var pagesLeftToday: Int { max(0, targetToday - pagesReadToday) }
    var isWirdDone: Bool { todayRecord.isComplete }
    /// How many of the house's five vent clusters are lit at night: today's reading in fifths,
    /// lit right to left as Arabic reads (GLASS.md). All five once it's done; none on a day with
    /// nothing set (the house stays as painted then).
    var litVents: Int? {
        guard targetToday > 0 else { return nil }
        if isWirdDone { return 5 }
        return min(5, pagesReadToday * 5 / targetToday)
    }
    var streak: Int { state.streak(asOf: today) }
    /// Nights stay on their evening's record through midnight, until Fajr.
    var nightDay: DayKey {
        prayerTimes?.nightDay(at: now, timeZone: timeZone) ?? DayKey(now, timeZone: timeZone)
    }

    /// Set when a khatmah has fallen behind (the plan already spread the missed pages).
    var catchUp: CatchUp? {
        guard !state.pausedDays.contains(today) else { return nil }
        // After Ramadan the leftover has its own offer («إكمال ختمة رمضان»); accepting its pace
        // set off «وزّعنا ما فات…» at once against the old even pace (r34).
        switch season {
        case .eid, .shawwal: return nil
        default: break
        }
        return WirdPlanner.catchUp(for: state.goal, on: today,
                                   pagesReadBefore: state.goalPagesCovered(before: today))
    }

    /// From Eid through Shawwal, the pages still unread in a khatmah whose finish day has passed:
    /// Home's way into «إكمال ختمة رمضان». Gone once a new finish day is accepted (r36 #7).
    var ramadanLeftover: Int? {
        state.ramadanLeftover(on: today, season: season)
    }

    /// How many rounds the passed khatmah holds (the leftover's words: «ختمة» or «ختمتَي»).
    var khatmahRounds: Int {
        if case let .khatmah(count, _, _, _) = state.goal { return count }
        return 1
    }

    /// A khatmah whose day has passed: the finish day that keeps its pace, and that day's target.
    var keepPaceFinish: (end: DayKey, perDay: Int)? {
        guard ramadanLeftover != nil else { return nil }
        return WirdPlanner.keepPaceFinish(for: state.goal, on: today, pagesReadBefore: state.goalPagesCovered(before: today))
    }

    /// The same khatmah at about five pages a day, to a later date; nil when that is no lighter.
    var lighterFinish: (end: DayKey, perDay: Int)? {
        guard ramadanLeftover != nil else { return nil }
        return WirdPlanner.lighterFinish(for: state.goal, on: today,
                                        pagesReadBefore: state.goalPagesCovered(before: today), hijri: hijri)
    }

    /// «الإكمال حتى ٦ شوّال»: the rest of a past khatmah at its own pace, to a new date.
    func finishAtSamePace() {
        syncClock()
        guard let plan = keepPaceFinish else { return }
        finishMovedAt = nil
        state.moveFinish(to: plan.end, today: today)
        refreshAndReschedule()
        Analytics.track(.goalSet, ["goal": "khatmah", "moved": "pace"])
    }

    /// «تخفيف القراءة إلى نحو ٥ صفحات يوميًا حتى ٢٥ شوّال»: every round left stays in the plan,
    /// only its pace and finish day change. It replaced two rounds with an open-ended daily goal
    /// (r36 #3).
    func finishLighter() {
        syncClock()
        guard let plan = lighterFinish else { return }
        finishMovedAt = nil
        state.moveFinish(to: plan.end, today: today)
        refreshAndReschedule()
        Analytics.track(.goalSet, ["goal": "khatmah", "moved": "light"])
    }

    /// After midnight the civil date might already be Eid. The sighting still belongs
    /// to the 29th until Fajr, even with a midnight reading reset.
    var eidMoonLength: Int? {
        guard let times = prayerDayTimes else { return nil }
        let evening = nightDay == civilToday ? season : hijri.season(on: nightDay)
        guard evening.awaitsEidMoon(afterMaghrib: now >= times.maghrib),
              case let .ramadan(_, length, _) = evening else { return nil }
        return length
    }

    private(set) var moonChangedAt: Date?

    /// From Ramadan 29 to the first week of Shawwal: this year's Ramadan length can be set in
    /// Settings, for anyone who missed the 29th evening's question on Home (the computed calendar
    /// had decided, and Eid could land a day off).
    var ramadanLengthYear: Int? {
        let d = hijriToday
        if d.month == HijriDate.ramadan && d.day >= 29 { return d.year }
        if d.month == HijriDate.shawwal && d.day <= 7 { return d.year }
        return nil
    }

    /// This year's sighting was chosen on this phone. Home then states the result plainly
    /// rather than offering the opposite sighting, which read as a newer announcement (r36).
    var eidMoonChosen: Bool { settings.ramadanLength?[hijriToday.year] != nil }

    /// «تغيير» under a chosen sighting: back to the computed calendar and its open question,
    /// without the undo flash.
    func clearEidMoonChoice() {
        syncClock()
        guard let length = eidMoonLength, eidMoonChosen else { return }
        settings.setRamadanLength(length == 29 ? 30 : 29, for: hijriToday.year)
    }

    /// What the sighting choice replaced, kept for its whole «تراجُع» window: a tap just after
    /// Fajr found the evening's question closed and left the choice in place (r37 #5).
    @ObservationIgnored private var moonUndo: (year: Int, previous: Int?)?

    func changeEidMoon() {
        syncClock()
        if moonChangedAt != nil, let undo = moonUndo {
            moonUndo = nil
            var lengths = settings.ramadanLength ?? [:]
            lengths[undo.year] = undo.previous
            // The settings setter clears the confirmation when the calendar changes.
            settings.ramadanLength = lengths.isEmpty ? nil : lengths
            return
        }
        guard let length = eidMoonLength else { return }
        let year = hijriToday.year
        moonUndo = (year, settings.ramadanLength?[year])
        settings.setRamadanLength(length == 29 ? 30 : 29, for: year)
        let stamp = Date.now
        moonChangedAt = stamp
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            if self?.moonChangedAt == stamp { self?.moonChangedAt = nil; self?.moonUndo = nil }
        }
    }

    /// Lighter load: finish the khatmah a week later. Nothing already read is lost.
    func moveFinishAWeekLater() {
        syncClock()
        guard state.goal.isKhatmah else { return }
        state.extendFinish(days: 7, today: today)
        refreshAndReschedule()
        Analytics.track(.goalSet, ["goal": "khatmah", "moved": "7"])
        // One tap changed the plan: Home offers «تراجُع» for a few seconds (r29), for this
        // plan only: a goal chosen meanwhile must not lose a week (r31).
        let stamp = Date.now
        finishMovedAt = stamp
        postponedGoal = state.goal
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            if self?.finishMovedAt == stamp { self?.finishMovedAt = nil }
        }
    }

    /// A day as «٧ شوّال», for the plan's dates on Home.
    /// A day and month: after a day number the month is genitive («١ ذي القعدة»).
    func hijriDayMonth(_ day: DayKey) -> String {
        let h = hijri.date(for: day)
        return "\(h.day.ar) \(ArabicDate.monthName(h.month, genitive: true))"
    }

    /// The khatmah's finish day, if the goal is one.
    var khatmahEnd: DayKey? {
        if case let .khatmah(_, _, end, _) = state.goal { return end }
        return nil
    }

    /// Set for a few seconds after «تأجيل الختمة أسبوعًا», while Home offers to undo it.
    private(set) var finishMovedAt: Date?
    @ObservationIgnored private var postponedGoal: WirdGoal?

    func undoFinishMove() {
        syncClock()
        defer { finishMovedAt = nil; postponedGoal = nil }
        guard finishMovedAt != nil, let postponed = postponedGoal, state.goal == postponed else { return }
        state.extendFinish(days: -7, today: today)
        refreshAndReschedule()
        Analytics.track(.goalSet, ["goal": "khatmah", "moved": "0"])
    }

    /// A khatmah's day comes from its finish; a daily goal is whatever its prayers add up to.
    var dayTotalIsFixed: Bool { state.goal.isKhatmah }

    /// The pages after each prayer, set by hand. A daily goal follows their sum.
    func setPrayerPages(_ split: [Int]) {
        settings.setPages(split, from: prayerSplit)
        let total = split.reduce(0, +)
        if case let .daily(pages) = state.goal, total > 0, total != pages { setGoal(.daily(pages: total)) }
    }

    /// The original full-day allocation for the onboarding preview.
    var prayerSplit: [Int] { WirdPlanner.prayerSplit(targetToday, over: settings.readingSlots, shares: settings.shares) }

    /// Before Fajr with a midnight reset, the row still belongs to last night's reading day.
    var livePrayerSplit: [Int] {
        guard settings.splitAfterPrayers, prayerDay == today, !state.pausedDays.contains(today) else {
            return Array(repeating: 0, count: PrayerSlot.obligatory.count)
        }
        let left = isWirdDone ? 0 : pagesLeftToday
        guard let times = prayerDayTimes else { return WirdPlanner.prayerSplit(left, over: settings.readingSlots, shares: settings.shares) }
        let split = ReminderPlanner.prayerSplit(target: targetToday, remaining: left, options: settings.reminderOptions,
                                                day: today, times: times, nextFajr: prayerTimes(on: today.next)?.fajr,
                                                now: now, prayed: prayersPrayed)
        // A prayer already past shows no count: its planned pages and what is left today never
        // added up (٥+٥+٧+٧+٧ beside «المتبقّي: ٢١», r29). The tiles of now and later share
        // what is left, so the row always sums to the day's remainder.
        return zip(PrayerSlot.obligatory, split).map { slot, pages in
            guard slot != currentPrayer, let start = times.time(slot), start <= now else { return pages }
            return 0
        }
    }

    /// Another day's prayer times with the reader's own settings (the onboarding plan made before
    /// Ramadan shows the first Ramadan day's, not today's).
    func prayerTimes(on day: DayKey) -> PrayerTimesDay? {
        PrayerCalculator.times(on: day, at: settings.effectiveLocation, method: settings.effectiveMethod,
                               hanafiAsr: settings.hanafiAsr, inRamadan: hijri.date(for: day).month == HijriDate.ramadan)
    }

    /// The obligatory prayer that comes next, for the home header.
    var nextPrayer: (slot: PrayerSlot, time: Date)? {
        if let next = prayerTimes?.next(after: now, includingPreviousNight: previousPrayerTimes) { return next }
        let tomorrow = DayKey(now, timeZone: timeZone).next
        return PrayerCalculator.times(on: tomorrow, at: settings.effectiveLocation, method: settings.effectiveMethod).map { (.fajr, $0.fajr) }
    }

    var isPremium: Bool { store.hasPlus || settings.cantAffordGranted }

    // MARK: Actions

    func markRead(page: Int) {
        // A page outside the mushaf would trap in `Quran.verses(onPage:)`; nothing calls it that
        // way, but a bad bookmark or demo must not crash the app.
        guard (1...Quran.pageCount).contains(page) else { return }
        if let part = readerPart {
            markFamilyRead(readerVerses(onPage: page), on: page, for: part)
            return
        }
        // The page belongs to the reading day of this instant, and is stamped with it.
        syncClock()
        let verses = quran.verses(onPage: page)
        readVerses.formUnion(verses)
        credits += circles.creditRead(verses, quran: quran)
        countPage(page)
    }

    /// Counts a page in the personal record. Reading for the family keeps the bookmark where it was.
    private func countPage(_ page: Int, keepBookmark: Bool = false, swipedAgain: Bool = false) {
        var updated = state
        let result = updated.markRead(page: page, day: today, at: now, coversNewRound: swipedAgain)
        if keepBookmark { updated.nextPage = state.nextPage }
        state = updated
        // A page read on one of the ten nights (after Maghrib, or before Fajr) also lights the
        // night's «قراءة القرآن»: the same reading was logged twice (r33). A tap still undoes it.
        let atNight = isNightNow
        // Only on a night whose record exists (or today's): creating last night's record after
        // the reading planned it at zero erased a missed target (r34).
        if result != .alreadyCounted, season.isLastTenNights, atNight,
           state.days[nightDay] != nil || nightDay == today,
           !(state.days[nightDay]?.night.contains(.quran) ?? false) {
            state.toggleNightDeed(.quran, day: nightDay)
        }
        handleReading(result)
        circles.reportProgress(day: today, pages: pagesReadToday, target: state.pausedDays.contains(today) ? 0 : targetToday, streak: 0)
        syncLock()
        syncWidgets()
    }

    func confirmPaperReading() {
        syncClock()
        let result = state.confirmPaperReading(on: today)
        handleReading(result)
        syncWidgets()
    }

    private func handleReading(_ result: MarkResult) {
        switch result {
        case .completedWird:
            notifications.cancelTodayNudge(today)
            Analytics.track(.wirdCompleted, ["pages": "\(targetToday)"])
        case .completedKhatmah:
            khatmahJustDone = true
            readVerses = []                         // a new khatmah starts with a clean slate
            Analytics.track(.wirdCompleted, ["khatmah": "1"])
        case .counted, .alreadyCounted:
            break
        }
        if result != .alreadyCounted { Task { await rescheduleNotifications() } }
    }

    /// A page asked for from outside the app (RootView goes there). The raw values are the widgets'
    /// links: khatmatalbait://read, khatmatalbait://today.
    enum Place: String { case reader = "read", today }
    var requestedPlace: Place?

    /// The page the reader shows. Set before switching to the Mushaf tab.
    var readerPage: Int = 1
    /// Bumped whenever something outside the reader asks it to open at `readerPage`, so the
    /// verse list jumps there even if the page number didn't change.
    private(set) var readerJump = 0

    private(set) var readerPart: FamilyPart?

    /// Why the family part open in the reader stopped being this reader's (r36 #4).
    enum FamilyPartChange { case redistributed, finished }

    /// Set while the open family part is no longer yours: the household finished its khatmah (a
    /// higher round) or the parts moved (someone joined, left or took it). The reader keeps its
    /// page, stops marking, and offers the way back to the family instead of jumping elsewhere.
    var readerPartChange: FamilyPartChange? {
        guard let part = readerPart, circles.assignment(part) == nil else { return nil }
        // Only the server's roster advances a house's round (r37 #3), and a house made offline is
        // found under its real id once it has one (r37 #6).
        if let house = circles.house(for: part), house.khatmahsCompleted > part.round {
            return .finished
        }
        return .redistributed
    }

    /// Start at the first outstanding page, even when an entire sura has already been credited.
    func prepareFamilyReading(juz: Int, in house: ReadingCircle) -> Int {
        readerPart = FamilyPart(circleID: house.id, round: house.khatmahsCompleted, juz: juz)
        let pages = readerPages
        return pages.first { !isReaderPageRead($0) } ?? pages.lowerBound
    }

    func openReaderAtBookmark() {
        openPersonalReader(at: state.nextPage)
    }

    /// The personal reader at a page (a khatmah's first gap), never inside a family part.
    func openPersonalReader(at page: Int) {
        readerPart = nil
        openReader(at: page)
    }

    func openReader(at page: Int) {
        readerPage = page
        readerJump += 1
    }

    // MARK: Verses

    /// A family page can straddle two parts. Only credit the verses actually read for this one.
    private func markFamilyRead(_ verses: [VerseRef], on page: Int, for part: FamilyPart) {
        guard circles.assignment(part)?.done == false, !verses.allSatisfy(readerMarks.contains) else { return }
        syncClock()
        credits += circles.creditRead(verses, quran: quran)
        guard !verses.allSatisfy(readVerses.contains) else { return }
        readVerses.formUnion(verses)
        // An earlier day's page can still have a verse missing after an undo. Never count it twice.
        guard !state.khatmahPages.contains(page), isPageFullyRead(page) else { return }
        countPage(page, keepBookmark: true)
    }

    /// The marks that hide cards and populate the reader’s undo history.
    var readerMarks: Set<VerseRef> {
        guard let part = readerPart else { return readVerses }
        return circles.creditedVerses(for: part)
    }

    var readerPages: ClosedRange<Int> {
        guard let part = readerPart else { return 1...Quran.pageCount }
        return quran.pages(inJuz: part.juz)
    }

    var readerSuras: ClosedRange<Int> {
        guard let part = readerPart else { return 1...114 }
        let first = quran.firstVerse(ofJuz: part.juz).sura
        guard part.juz < Quran.juzCount else { return first...114 }
        let next = quran.firstVerse(ofJuz: part.juz + 1)
        return first...(next.aya == 1 ? next.sura - 1 : next.sura)
    }

    func readerVerses(inSura sura: Int) -> [VerseRef] {
        let refs = (1...quran.sura(sura).ayas).map { VerseRef(sura, $0) }
        guard let part = readerPart else { return refs }
        return refs.filter { quran.juz(of: $0) == part.juz }
    }

    func readerVerses(onPage page: Int) -> [VerseRef] {
        let refs = quran.verses(onPage: page)
        guard let part = readerPart else { return refs }
        return refs.filter { quran.juz(of: $0) == part.juz }
    }

    func isReaderPageRead(_ page: Int) -> Bool {
        guard readerPart != nil else { return todayRecord.pages.contains(page) }
        return readerVerses(onPage: page).allSatisfy(readerMarks.contains)
    }

    /// A swipe on a verse card: marks it read (or unmarks it). When the last verse of a page is
    /// marked, the page counts toward today's reading.
    func toggleVerse(_ ref: VerseRef) {
        if let part = readerPart {
            guard quran.juz(of: ref) == part.juz else { return }
            if readerMarks.contains(ref) {
                circles.uncreditRead(ref, for: part)
            } else {
                markFamilyRead([ref], on: quran.page(of: ref), for: part)
            }
            return
        }
        // The clock first: a boundary at this instant (1 Ramadan's fresh round) clears the marks
        // before this one is added, not after it has completed a page with them (r28 #5).
        syncClock()
        if readVerses.contains(ref) {
            readVerses.remove(ref)
            circles.uncreditRead(ref)
            return
        }
        readVerses.insert(ref)
        credits += circles.creditRead([ref], quran: quran)
        let page = quran.page(of: ref)
        // Count the page without crediting it again: the family has this verse already, and a
        // whole-page replay could land in the round this very verse just opened (r28 #1).
        // Every verse swiped anew is a real re-read, so it covers a round closed earlier today.
        if quran.verses(onPage: page).allSatisfy(readVerses.contains) { countPage(page, swipedAgain: true) }
    }

    /// «قرأتُ صفحة ١٠١» at a page's end in the verse reader: these verses, all on `page`, as if each
    /// were swiped in turn, but saved, credited and counted once.
    func markVerses(_ refs: [VerseRef], on page: Int) {
        if let part = readerPart {
            markFamilyRead(refs.filter { quran.juz(of: $0) == part.juz }, on: page, for: part)
            return
        }
        syncClock()
        let fresh = refs.filter { !readVerses.contains($0) }
        guard !fresh.isEmpty else { return }
        readVerses.formUnion(fresh)
        credits += circles.creditRead(fresh, quran: quran)
        if isPageFullyRead(page) { countPage(page, swipedAgain: true) }
    }

    /// «قراءتها من جديد»: a finished sura's verses come back to be read again (al-Kahf on a Friday,
    /// al-Mulk at night). Only the cards' marks are cleared: the khatmah keeps the pages, the family
    /// its part, and a page read again on another day counts toward that day's reading.
    func readAgain(sura: Int) {
        guard readerPart == nil else { return }
        syncClock()
        readVerses.subtract(readerVerses(inSura: sura))
    }

    /// What one mark changed, so «تراجُع» can give back exactly that.
    struct ReadingMark {
        let page: Int
        /// The verses it marked where it was made (the mushaf, or a house's part), and those new to the mushaf.
        let verses: [VerseRef]
        /// The reading day it was made on.
        let day: DayKey
        fileprivate let personal: Set<VerseRef>
        fileprivate let part: FamilyPart?
        fileprivate let credits: [FamilyCredit]
        fileprivate let receipt: WirdState.PageReceipt?
        /// The night of the last ten it lit for «قراءة القرآن».
        fileprivate let night: DayKey?
    }

    enum Marked {
        case mark(ReadingMark)
        /// Read already: what was marked before can still be taken back.
        case nothing
        /// It finished the khatmah: that clears the marks and begins a new round, which isn't a slip to take back.
        case khatmah
    }

    /// Collected while `marking` runs: each house's credit for what is being marked.
    @ObservationIgnored private var credits: [FamilyCredit] = []

    /// Marks something read and hands back its undo.
    func marking(_ refs: [VerseRef], on page: Int, _ mark: () -> Void) -> Marked {
        syncClock()
        let before = state, personal = readVerses, shown = readerMarks
        credits = []
        mark()
        defer { credits = [] }
        guard state.khatmahsCompleted == before.khatmahsCompleted else { return .khatmah }
        let fresh = refs.filter { !shown.contains($0) }
        guard state != before || !fresh.isEmpty else { return .nothing }
        let lit = state.days[nightDay]?.night.contains(.quran) == true && before.days[nightDay]?.night.contains(.quran) != true
        return .mark(ReadingMark(page: page, verses: fresh, day: today, personal: readVerses.subtracting(personal), part: readerPart,
                                 credits: credits, receipt: state.receipt(for: page, on: today, since: before),
                                 night: lit ? nightDay : nil))
    }

    /// «تراجُع» is for the mark just made, so it goes when its day has: the next morning one tap took the last
    /// page out of a finished yesterday, and the run with it, for good (review, 24 Dec 2026). The reading
    /// history still gives the verse back.
    func canUndo(_ marks: [ReadingMark]) -> Bool { readerPartChange == nil && marks.last?.day == today }

    /// The verses come back, and with them what they had counted: the page on its own day, its place in the
    /// khatmah, the bookmark, the houses' credit. Whatever else has been logged since stays.
    func undo(_ mark: ReadingMark) {
        syncClock()
        guard mark.part == readerPart, readerPartChange == nil, mark.day == today else { return }
        circles.takeBack(mark.credits)
        readVerses.subtract(mark.personal)
        guard let receipt = mark.receipt else { return }
        var updated = state
        updated.takeBack(receipt)
        if let night = mark.night, updated.days[night]?.night.contains(.quran) == true { updated.toggleNightDeed(.quran, day: night) }
        state = updated
        circles.reportProgress(day: today, pages: pagesReadToday, target: state.pausedDays.contains(today) ? 0 : targetToday, streak: 0)
        syncLock()
        syncWidgets()
        Task { await rescheduleNotifications() }
    }

    func isPageFullyRead(_ page: Int) -> Bool {
        quran.verses(onPage: page).allSatisfy(readVerses.contains)
    }

    /// Apply the changed target to today's record, circles, lock and reminder queue together.
    private func refreshAndReschedule() {
        refreshDay()
        Task { await rescheduleNotifications() }
    }

    private(set) var notificationStatus: UNAuthorizationStatus = .notDetermined
    var remindersAllowed: Bool {
        frozenNow != nil || notificationStatus == .authorized || notificationStatus == .provisional
    }
    var remindersDenied: Bool { notificationStatus == .denied }

    func updateNotificationPermission(request: Bool = false) async {
        guard frozenNow == nil else { return }
        let status = await notifications.authorization()
        // Old installs saved the default prayer switch even when onboarding was deferred.
        if settings.readingReminders == nil {
            var migrated = settings
            migrated.readingEnabled = status == .authorized || status == .provisional
            if !migrated.readingEnabled { migrated.prayerReminders = false }
            settings = migrated
        }
        notificationStatus = request ? await notifications.authorization(request: true) : status
    }

    func reminderBinding(_ key: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
        Binding(get: { self.remindersAllowed && self.settings[keyPath: key] }, set: { enabled in
            Task {
                if enabled { await self.updateNotificationPermission(request: true) }
                self.settings[keyPath: key] = enabled
                // A previously denied preference may already be true.
                if enabled { await self.rescheduleNotifications() }
            }
        })
    }

    /// The files couldn't be read at launch (the phone not yet unlocked since it started): the app
    /// waits on a plain page rather than showing onboarding to someone with a record (r44 #3).
    /// Stored, so the page is observed and goes once the files are read.
    private(set) var storageLocked = false

    /// Reads the files again once the phone is unlocked, and only then lets the day, the reminders
    /// and the saves go on (they were blocked so nothing overwrote the real data).
    func reloadAfterUnlock() {
        guard frozenNow == nil else { return }
        // First, and whether or not these were blocked: the houses' files are read a moment before them at
        // launch, and an unlock between the two would leave the houses shut until the app was force-quit.
        circles.restoreAfterUnlock()
        guard storage.hasBlocked else { return }
        storage.retryBlocked()
        let settings = storage.load(AppSettings.self, from: "settings")
        let state = storage.load(WirdState.self, from: "wird")
        let verses = storage.load(Set<VerseRef>.self, from: "verses")
        guard !storage.hasBlocked else { return }
        settingsValue = settings ?? AppSettings()
        lookValue = settingsValue.readerLook
        stateValue = state ?? AppModel.defaultState()
        readVersesValue = verses ?? []
        storageLocked = false
        // The clock had stood still since the launch, perhaps the evening before: a Fajr ticked on the lock
        // screen since then looked like tomorrow's, and was refused.
        now = .now
        refreshDay()
        tickHeldPrayers()
        Task { await rescheduleNotifications() }
    }

    func rescheduleNotifications() async {
        // Never plan from the empty defaults of a run that couldn't read its files yet: that
        // removed every pending reminder (r44 #3).
        guard frozenNow == nil, !storage.hasBlocked else { return }
        await notifications.reschedule(settings: settings, state: state, hijri: hijri)
    }

    // MARK: Prayer pause

    /// The day Home's five prayers belong to: before Fajr it is still the evening's day (last
    /// night's Isha is its prayer), whichever rule starts the reading day.
    var prayerDay: DayKey { nightDay }
    /// That day's prayer times.
    var prayerDayTimes: PrayerTimesDay? {
        if let times = prayerTimes, now < times.fajr { return previousPrayerTimes }
        return prayerTimes
    }
    /// The prayers ticked on that day.
    var prayersPrayed: Set<PrayerSlot> { state.existingRecord(for: prayerDay)?.prayers ?? [] }

    /// The prayer whose time it is (nil between sunrise and Dhuhr).
    var currentPrayer: PrayerSlot? {
        if let times = prayerTimes, now < times.fajr { return previousPrayerTimes?.current(at: now) }
        return prayerTimes?.current(at: now)
    }

    /// Starts a prayer pause: the chosen apps lock for its length when the lock can (never shorter
    /// than iOS allows), and the length is remembered for next time.
    func startPause(minutes: Int) {
        // One instant decides the prayer, its day and the start, so a pause begun just after
        // Fajr is Fajr's, not last night's Isha's.
        syncClock()
        guard settings.activePause == nil, settings.pendingPause == nil else { return }
        let locks = FeatureFlags.lock && lock.canPausePrayer
        let length = locks ? max(LockShield.shortestPauseMinutes, minutes) : minutes
        settings.pauseLength = minutes
        let pause = PrayerPause(slot: currentPrayer, start: now, minutes: length, locks: locks, day: prayerDay)
        settings.activePause = pause
        beginCountdown(pause)
        if locks { lock.startPrayerPause(minutes: length) }
        Analytics.track(.prayerPauseStarted)
    }

    private var countdown: PauseCountdown?
    private var expiryTask: Task<Void, Never>?

    private func beginCountdown(_ pause: PrayerPause) {
        guard frozenNow == nil else { return }
        let timer = PauseCountdown(pause, savedEnd: settings.pauseDeadline, wallNow: Date())
        countdown = timer
        expiryTask = Task { [weak self] in
            do { try await ContinuousClock().sleep(until: timer.deadline) } catch { return }
            self?.expirePauseIfNeeded()
        }
        expirePauseIfNeeded()
    }

    func remainingTime(for pause: PrayerPause) -> TimeInterval {
        guard settings.activePause == pause else { return 0 }
        if let frozenNow { return max(0, pause.end.timeIntervalSince(frozenNow)) }
        return countdown?.remaining() ?? 0
    }

    func expirePauseIfNeeded() {
        guard let pause = settings.activePause, let countdown else { return }
        if countdown.remaining() > 0 {
            // A significant clock change triggers tick(). Keep a corrected deadline for relaunch.
            let end = countdown.recoveryEnd(wallNow: Date())
            if abs(end.timeIntervalSince(settings.pauseDeadline ?? pause.end)) > 1 {
                settings.pauseDeadline = end
            }
            return
        }
        endPause(pause, awaitingConfirmation: pause.needsConfirmation(in: state))
    }

    private func endPause(_ pause: PrayerPause, awaitingConfirmation: Bool) {
        expiryTask?.cancel()
        expiryTask = nil
        countdown = nil
        if pause.locks { lock.endPrayerPause() }
        var updated = settings
        updated.pauseDeadline = nil
        updated.activePause = nil
        updated.pendingPause = awaitingConfirmation ? pause : nil
        settings = updated
    }

    func dismissConfirmation(of pause: PrayerPause) {
        if settings.pendingPause == pause { settings.pendingPause = nil }
    }

    func confirmPrayer(of pause: PrayerPause) {
        guard settings.activePause == pause || settings.pendingPause == pause else { return }
        if state.confirmPrayer(of: pause, fallbackDay: prayerDay) {
            syncWidgets()
            Task { await rescheduleNotifications() }
        }
        if settings.activePause == pause {
            endPause(pause, awaitingConfirmation: false)
        } else {
            dismissConfirmation(of: pause)
        }
    }

    /// A prayer not ticked whose time hasn't come yet on the row's day. Home asks before logging
    /// it: a stray tap on a later prayer used to tick it and cancel its reminder.
    func isAheadOfTime(_ slot: PrayerSlot) -> Bool {
        guard !prayersPrayed.contains(slot), let time = prayerDayTimes?.time(slot) else { return false }
        return time > now
    }

    func togglePrayer(_ slot: PrayerSlot) {
        // The row on screen belonged to `shown`. If Fajr passed since it was drawn, the tap was
        // aimed at last night's row: let it redraw for the new day rather than log a prayer the
        // person never saw.
        let shown = prayerDay
        syncClock()
        guard prayerDay == shown else { return }
        state.togglePrayer(slot, day: prayerDay)
        if let pending = settings.pendingPause, pending.day == prayerDay, pending.slot == slot {
            dismissConfirmation(of: pending)
        }
        syncWidgets()
        // Logging removes the prayer's reminder; undoing brings it back if its time is still
        // ahead. The rebuild runs through the scheduler's serial queue, so taps can't race.
        Task { await rescheduleNotifications() }
    }

    /// «تسجيل الصلاة» on a prayer's reminder: ticks that prayer on its own day, once. Unlike a tap on
    /// Home it never unticks, and never writes over files still locked since the phone started.
    func logPrayer(_ slot: PrayerSlot, day: DayKey) async {
        reloadAfterUnlock()
        guard frozenNow == nil else { return }
        guard !storage.hasBlocked else {
            // Pressed on the lock screen before the phone's first unlock: kept until the record can be read.
            storage.hold(HeldPrayer(slot: slot, day: day), as: Self.heldPrayers)
            return
        }
        syncClock()
        guard tickPrayer(slot, day: day) else { return }
        await rescheduleNotifications()
    }

    private static let heldPrayers = "held-prayers"

    private func tickHeldPrayers() {
        for prayer in storage.takeHeld(HeldPrayer.self, from: Self.heldPrayers) { tickPrayer(prayer.slot, day: prayer.day) }
    }

    @discardableResult
    private func tickPrayer(_ slot: PrayerSlot, day: DayKey) -> Bool {
        guard day <= prayerDay, state.logPrayer(slot, day: day, today: today) else { return false }
        if let pending = settings.pendingPause, pending.day == day, pending.slot == slot {
            dismissConfirmation(of: pending)
        }
        syncWidgets()
        return true
    }

    /// Between Maghrib and Fajr. Only then has the night the checklist belongs to begun: by day the
    /// tiles waited for tonight, and last night's qiyam logged after school lit the wrong night (r36).
    var isNightNow: Bool {
        // No prayer times (far north in winter): a plain evening window, 18:00 to 05:00, so the
        // tiles don't open at noon for tomorrow's night (r37 #11).
        guard let times = prayerTimes else {
            var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
            let hour = cal.component(.hour, from: now)
            return hour >= 18 || hour < 5
        }
        return currentPrayer == .maghrib || currentPrayer == .isha || now < times.fajr
    }

    func toggleNightDeed(_ deed: NightDeed) {
        // Same as a prayer: a tap on a night checklist that turned over at Fajr is not applied.
        let shown = nightDay
        syncClock()
        guard nightDay == shown, isNightNow else { return }
        state.toggleNightDeed(deed, day: nightDay)
    }

    func toggleShawwalFast(_ index: Int) {
        // No fasting on Eid day itself (the boxes are faded then, r33).
        guard season != .eid(day: 1) else { return }
        state.toggleShawwalFast(index, hijriYear: hijriToday.year)
    }

    func pauseToday() {
        // The card said "today"; if the reading day turned since, let it redraw first.
        let shown = today
        syncClock()
        guard today == shown else { return }
        if state.pausedDays.contains(today) { state.pausedDays.remove(today) } else { state.pausedDays.insert(today) }
        readingPlanChanged()
    }

    /// Goal edits can change completion without a page being read or a setting changing.
    private func readingPlanChanged() {
        circles.reportProgress(day: today, pages: pagesReadToday, target: state.pausedDays.contains(today) ? 0 : targetToday, streak: 0)
        syncLock()
        syncWidgets()
        Task { await rescheduleNotifications() }
    }

    func setGoal(_ goal: WirdGoal) {
        syncClock()
        finishMovedAt = nil                     // a new plan has nothing to undo
        state.setGoal(goal, today: today)
        refreshAndReschedule()
        Analytics.track(.goalSet, ["goal": goal.isKhatmah ? "khatmah" : "daily"])
    }

    /// How many khatmahs the Ramadan options offer (1 to 3). A day holds at most one mushaf (a
    /// page counts once a day), so on Ramadan's last day only one khatmah is offered.
    var ramadanKhatmahChoices: [Int] {
        guard let w = ramadanWindow else { return [] }
        return Array(1...WirdPlanner.maxKhatmahs(days: w.end.days(since: w.start) + 1))
    }

    /// Goal options for onboarding: in or just before Ramadan, khatmahs by the end of Ramadan.
    var ramadanWindow: (start: DayKey, end: DayKey)? {
        hijri.ramadanWindow(civil: civilToday, reading: today)
    }

    func chooseRamadanGoal(count: Int, warmUp: Bool = false) {
        syncClock()
        guard let window = ramadanWindow, ramadanKhatmahChoices.contains(count) else { return }
        let goal = hijri.ramadanGoal(count: count, window: window)
        if today >= window.start {
            // A warm-up's scheduled plan must not take over again on 1 Ramadan.
            settings.scheduledGoal = nil
            setGoal(goal)
        } else {
            if warmUp { setGoal(.daily(pages: 5)) }
            settings.scheduledGoal = goal
        }
    }

    /// «بدء قراءة يومية من ٥ صفحات»: a light daily wird once a khatmah plan is finished (in Ramadan
    /// or after). Any season: Home offered it only in Shawwal, and a finished plan sat on
    /// «لا قراءة محدّدة اليوم» the rest of the year (r33). Never for a plan with pages left: at Eid
    /// it swapped two rounds for an open-ended goal (r36 #3); that plan's lighter way is
    /// `finishLighter`.
    func startLightWird() {
        syncClock()
        guard state.goal.isKhatmah, state.isKhatmahGoalFinished else { return }
        setGoal(.daily(pages: 5))
    }
}
