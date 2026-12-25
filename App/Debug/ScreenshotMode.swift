import UIKit
import WirdCore

/// Launch with `-screenshot <screen>` to open straight onto a screen with demo data.
/// Used by CI (.github/workflows/ios.yml) and for App Store screenshots. Never touches real data.
enum ScreenshotMode {
    /// The screen to open, without a "+ship" suffix.
    static var screen: String? {
        raw.map { $0.hasSuffix(shipSuffix) ? String($0.dropLast(shipSuffix.count)) : $0 }
    }
    /// "paywall-held30", "paywall-price-held70": the slide between the two steps of Plus, stopped on its way.
    static var held: CGFloat? {
        guard let screen, let at = screen.range(of: "-held[0-9]{2}$", options: .regularExpression) else { return nil }
        return Double(screen[at].dropFirst(5)).map { CGFloat($0 / 100) }
    }
    /// Nothing moves by itself, so every shot of a screen is the same; measuring the app's smoothness is an exception, and
    /// "circle-empty-alive": all that moves on a person's phone moves, for what no still picture can show.
    static var still: Bool {
        #if DEBUG
        if LiveTest.mode != nil { return true }
        #endif
        #if DEBUG || TEST_COPY
        if TestDesk.screen != nil { return false }
        #endif
        return screen != nil && !Smoothness.isOn && screen?.hasSuffix("-alive") != true
    }
    /// "home+ship": the screen as the shipping app shows it. Screenshot builds otherwise always
    /// show the lock for design review; App Store captures must not until Family Controls is
    /// granted (FeatureFlags.lockEntitled).
    static var shipping: Bool { raw?.hasSuffix(shipSuffix) ?? false }

    /// While the main thread answers nothing for two seconds a file says so, and `scripts/ci-finger.sh` looks at once
    /// at what holds it: on the slowest Macs an app has stood still for up to 46 seconds under a finger.
    static func watchForStalls() {
        guard still else { return }
        let flag = FileManager.default.temporaryDirectory.appendingPathComponent("stalled")
        try? FileManager.default.removeItem(at: flag)
        Thread.detachNewThread {
            while true {
                let answered = DispatchSemaphore(value: 0), asked = Date()
                DispatchQueue.main.async { answered.signal() }
                if answered.wait(timeout: .now() + 2) == .timedOut {
                    try? Data().write(to: flag)
                    answered.wait()
                    try? FileManager.default.removeItem(at: flag)
                    SwipeLog.note("STALL of \(Date().timeIntervalSince(asked)) s")
                }
                Thread.sleep(forTimeInterval: 0.5)
            }
        }
    }

    /// "reader-busy": the app stands still for two seconds, looks up for a tenth of one, and so on, as on a phone with far
    /// too much to do. A whole swipe made meanwhile is waiting for it when it does.
    @MainActor static func standStill() {
        Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in Thread.sleep(forTimeInterval: 2.2) }
    }

    /// CI waits for this file before taking the shot (`scripts/ci-shoot.sh`): launches on the Intel runner vary by
    /// several seconds, so a fixed sleep catches sheets not yet open.
    @MainActor static func markReady() {
        guard screen != nil else { return }
        // Whether it is in front as well: on a slow Mac the app has been ready behind the phone's home screen.
        let state = UIApplication.shared.applicationState == .active ? "front" : "behind"
        try? Data(state.utf8).write(to: FileManager.default.temporaryDirectory.appendingPathComponent("screenshot-ready"))
    }

    private static let shipSuffix = "+ship"
    /// Never in the App Store's build: Apple allows no hidden features there (App Review 2.5.19). The simulator's
    /// optimised build (`scripts/ci-smooth.sh`) and the copy on the owner's phone (`TEST_COPY`) keep it.
    private static var raw: String? {
        #if DEBUG || TEST_COPY
        if let screen = TestDesk.screen { return screen }
        #endif
        #if DEBUG || TEST_COPY || targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screenshot"), i + 1 < args.count else { return nil }
        return args[i + 1]
        #else
        return nil
        #endif
    }
}

/// A frozen moment with believable data: Riyadh, 12 Ramadan 1448 (19 Feb 2027) in the afternoon.
struct DemoScenario {
    var now: Date
    var state: WirdState
    var settings: AppSettings
    var circles: [ReadingCircle]

    static func make(for screen: String) -> DemoScenario {
        let tz = TimeZone(identifier: "Asia/Riyadh")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let shortRamadan = screen == "eid-short-finish" || screen == "record-short"
        let year = shortRamadan ? 1451 : 1448
        let start = HijriCalendar(timeZone: tz).ramadan(ofHijriYear: year)!.start
        var day = start.adding(days: 11)                           // 12 Ramadan
        var hour = 17, minute = 5
        var readToday = 12
        var settings = AppSettings()

        switch screen {
        case "lastten", "home-lastten", "lastten-day":           // home-lastten: Home with its way into the Last Ten; -day: 10:00, tiles wait for Maghrib
            day = start.adding(days: 21)                           // 22 Ramadan evening -> tonight is night 23
            hour = 21; minute = 40
        case "lastten-late":                                       // later in the ten, one night missed
            day = start.adding(days: 25)                           // 26 Ramadan evening -> tonight is night 27
            hour = 21; minute = 40
        case "home-lastten-even":
            day = start.adding(days: 22)                           // 23 Ramadan evening -> tonight is night 24
            hour = 21; minute = 40
        case "motion":                                             // the motion demo (HomeView): night, two pages in
            hour = 21; minute = 30; readToday = 2
        // The khatmah's last page is today's last too, so today is done on its page:
        // its streak counts today (one more than Home's) and the lock line says the apps are open.
        case "home-done", "reader-done", "completion-khatmah":
            readToday = 21
        // The Today screen through the day (Riyadh, 12 Ramadan).
        case let s where s.hasSuffix("-friday"): readToday = 0       // al-Kahf read, the khatmah waiting at page 232
        // The day's last page, in either layout; "-focus-done": read by itself, with the card away.
        case let s where s.hasPrefix("reader-pages-last") || s.hasPrefix("reader-last"): readToday = 20
        case "home-dawn": hour = 5; minute = 40; readToday = 3
        case "home-day": hour = 10; minute = 0; readToday = 6
        case "home-golden": hour = 16; minute = 40; readToday = 9
        case "home-sunset": hour = 17; minute = 52; readToday = 14
        case "home-night": hour = 21; minute = 30; readToday = 16
        case "lock-prayer": hour = 15; minute = 30; readToday = 12       // the apps locked for Asr, six minutes in
        case "home-prayers": hour = 13; minute = 30; readToday = 6
        case "home-prayers-night": hour = 21; minute = 30; readToday = 16
        case "preramadan", "preramadan-gap":                      // -gap: the warm-up reached page 604 past a skipped stretch
            day = start.adding(days: -9)
            hour = 10; minute = 15
        case let s where s.hasPrefix("onboarding"):
            day = DayKey(year: 2027, month: 1, day: 20)          // launch week, 19 days before Ramadan
            hour = 20; minute = 30
        case "shawwal", "shawwal-more", "shawwal-done":                           // shawwal-more: scrolled to the fasts card (two kept)
            day = start.adding(days: 36)
            hour = 10
        // 4 Shawwal after skipping Eid, Ramadan's khatmah unfinished (480 of 604): the leftover row
        // on the day card; "shawwal-finish" with «إكمال ختمة رمضان» open.
        case "shawwal-behind", "shawwal-finish":
            day = start.adding(days: 32)
            hour = 10
        // 1 Shawwal: this Ramadan has 29 days. "eid-behind": Ramadan's khatmah unfinished (480
        // of 604 read), its leftover row on the day card; "eid-finish" with «إكمال ختمة رمضان»
        // open; "eid-finish-two": the same for two planned rounds, 500 of 1208 read.
        // "record-eid": the record on Eid, the streak above Ramadan's month and Shawwal's.
        case "shawwal-overdue":                                  // 26 Shawwal, missed the last five days
            day = start.adding(days: 54)
            hour = 10
        case "settings-next-goal":                              // A saved three-round finish overlaps Ramadan 1449
            day = DayKey(year: 2028, month: 1, day: 27)
        case "eid-short-finish", "record-short":                 // 155 pages left, finish on 1 Dhu al-Qa’dah
            settings.ramadanLength = [year: 29]
            day = start.adding(days: 29)
            hour = 9
        case "eid", "eid-behind", "eid-finish", "eid-finish-two", "eid-three-finish", "record-eid", "settings-eid", "lock-eid":    // settings-eid: the Ramadan length row
            day = start.adding(days: 29)
            hour = 9
        // 27 Ramadan, the khatmah read by the 26th: after Asr is logged (reading), and "home-finished-isha" at Isha
        // unlogged (the named pause stays).
        case "home-finished", "home-finished-isha", "year-plus":
            day = start.adding(days: 26)
            readToday = 0
            if screen == "home-finished-isha" { hour = 20; minute = 30 }
        case "ramadan-last-evening", "ramadan-moon-chosen":        // 29 Ramadan at 21:30: Eid if the moon is seen
            // "ramadan-moon-chosen": the family already said the moon wasn't seen.
            if screen == "ramadan-moon-chosen" { settings.ramadanLength = [1448: 30] }
            day = start.adding(days: 28)
            hour = 21; minute = 30
        case "ramadan-day-30", "eid-after-30":
            settings.ramadanLength = [1448: 30]
            day = start.adding(days: screen == "ramadan-day-30" ? 29 : 30)
            hour = 9
        default:
            break
        }
        // "home-t1735", "circle-t1735": any screen at a time of its own (17:35).
        if let r = screen.range(of: "-t[0-9]{4}(?=$|-)", options: .regularExpression), let hhmm = Int(screen[r].dropFirst(2)) {
            hour = hhmm / 100; minute = hhmm % 100
        }
        // Other screens can be shot at another hour too: "circle-night", "juz-dawn", …
        if !screen.hasPrefix("home") {
            if screen.hasSuffix("-night") { hour = 21; minute = 30 }
            if screen.hasSuffix("-dawn") { hour = 5; minute = 40 }
            if screen.hasSuffix("-day") { hour = 10; minute = 0 }
            if screen.hasSuffix("-sunset") { hour = 18; minute = 5 }
        }
        var now = cal.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))!
        let riyadh = PrayerLocation(latitude: 24.7136, longitude: 46.6753, timeZoneID: "Asia/Riyadh", countryCode: "SA", cityName: "الرياض")
        // "home-at-asr", …: Home at the very minute a prayer's time begins, to compare with that
        // prayer's pause card. "pause-fajr", "pause-maghrib": seven minutes into those pauses.
        if let slot = PrayerSlot.obligatory.first(where: { screen == "home-at-\($0.rawValue)" || screen == "pause-\($0.rawValue)" }),
           let at = PrayerCalculator.times(on: day, at: riyadh, method: PrayerMethod.forCountry("SA"), inRamadan: true)?.time(slot) {
            now = screen.hasPrefix("home") ? at : at.addingTimeInterval(7 * 60)
            hour = cal.component(.hour, from: now); minute = cal.component(.minute, from: now)
        }

        settings.location = riyadh
        let window = settings.hijri.ramadan(ofHijriYear: year)!
        let threeRounds = screen == "eid-three-finish" || screen == "settings-next-goal"
        let rounds = threeRounds ? 3 : (screen == "eid-finish-two" ? 2 : 1)
        var state = WirdState(goal: settings.hijri.ramadanGoal(count: rounds, window: window))
        var page = 1
        var d = start
        // "home-moved": the behind days, just after «تأجيل الختمة أسبوعًا» (its undo showing).
        let behind = screen == "home-behind" || screen == "home-moved"
        let isEid = ["eid", "eid-behind", "eid-finish", "eid-finish-two", "record-eid", "eid-after-30", "settings-eid", "lock-eid"].contains(screen)
        let readInRamadan: Int?
        switch screen {
        case "eid-behind", "eid-finish", "shawwal-behind", "shawwal-finish", "shawwal-overdue": readInRamadan = 480
        case "eid-finish-two": readInRamadan = 500
        case "eid-three-finish", "settings-next-goal": readInRamadan = 100
        case "eid-short-finish", "record-short": readInRamadan = 449
        default: readInRamadan = nil
        }
        while d < day {
            let target = state.record(for: d).target
            let i = d.days(since: start)
            // "eid-behind": a little under the plan every day, 480 pages by the month's end; nothing
            // on the days of Eid ("shawwal-behind" skipped them).
            if let readInRamadan {
                if i < 29 {
                    let n = readInRamadan * (i + 1) / 29 - readInRamadan * i / 29
                    for _ in 0..<n { state.markRead(page: page, day: d); page += 1 }
                } else if screen == "shawwal-overdue" && i < 49 {
                    if i == 29, let plan = WirdPlanner.lighterFinish(for: state.goal, on: d,
                                                                   pagesReadBefore: readInRamadan, hijri: settings.hijri) {
                        state.moveFinish(to: plan.end, today: d)
                    }
                    for _ in 0..<5 { state.markRead(page: page, day: d); page += 1 }
                } else if screen == "settings-next-goal" {
                    // The old lighter finish stored only these dates.
                    state.goal = .khatmah(count: 3, start: start, end: DayKey(year: 2028, month: 2, day: 14))
                    break
                }
                d = d.next
                continue
            }
            // "home-finished": a few pages over the plan every day, so the last is read on the 26th.
            if screen.hasPrefix("home-finished") || screen == "year-plus" {
                for _ in 0..<min(24, Quran.pageCount + 1 - page) { state.markRead(page: page, day: d); page += 1 }
                d = d.next
                continue
            }
            // "home-behind": a few busy days with nothing read, to show the catch-up note.
            // The record reads the same days as Home: a missed day there alone made its streak say
            // seven while Home's header and the completion said eleven in the same set of shots.
            let skipped = behind && (4...7).contains(d.days(since: start))
            if !skipped { for _ in 0..<target { state.markRead(page: page, day: d); page += 1 } }
            d = d.next
        }
        if readInRamadan == nil && !screen.hasPrefix("preramadan") && !isEid && !screen.hasPrefix("shawwal") && !screen.hasPrefix("onboarding") {
            for _ in 0..<(behind ? 4 : readToday) { state.markRead(page: page, day: day); page += 1 }
            if screen.hasPrefix("completion-khatmah") {      // finished in truth: the next one begins at al-Fatiha
                state.markRead(page: Quran.pageCount, day: day)
                _ = state.confirmPaperReading(on: day)
            }
            if screen.hasSuffix("-friday") { for p in 293...304 { state.markRead(page: p, day: day) } }
            // Only prayers whose time has come are logged (Riyadh, 19 Feb 2027: 5:06, 12:07, 3:24 pm, 5:50 pm).
            let mins = hour * 60 + minute
            for (slot, at) in [(PrayerSlot.fajr, 5 * 60 + 6), (.dhuhr, 12 * 60 + 7), (.asr, 15 * 60 + 24), (.maghrib, 17 * 60 + 50)]
            // The one "pause-done" asks about isn't, or there is nothing to ask; nor the one the apps are locked for.
            where mins >= at && !(["pause-done", "lock-prayer"].contains(screen) && slot == .asr) { state.togglePrayer(slot, day: day) }
        }
        // "year": the year, free, after two months of reading; "year-plus": the same with Plus, on 27 Ramadan. Rajab was read whole, Sha'ban with too many gaps.
        if screen.hasPrefix("year") {
            for back in 1...55 where back > 27 || back % 3 != 0 {
                let dd = start.adding(days: -back)
                var record = DayRecord(target: 5)
                record.pages = (1...5).map { (55 - back) * 5 + $0 }
                state.days[dd] = record
            }
        }
        if screen.hasPrefix("lastten") {
            // "lastten": nights 21 and 22 kept, and two of tonight's deeds done. "lastten-late":
            // tonight is 27; 21–23, 25 and 26 kept, 24 missed, one of tonight's deeds done.
            let kept: [(Int, [NightDeed])] = screen == "lastten-late"
                ? [(-6, [.qiyam]), (-5, [.quran, .dua]), (-4, [.quran]), (-2, [.sadaqah, .dua]), (-1, [.qiyam, .quran]), (0, [.quran])]
                : [(-2, [.qiyam, .dua]), (-1, [.quran]), (0, [.quran, .dua])]
            for (offset, deeds) in kept where !(screen == "lastten-day" && offset == 0) {
                for deed in deeds { state.toggleNightDeed(deed, day: day.adding(days: offset)) }
            }
        }
        if screen == "shawwal-more" || screen == "shawwal-done" {
            // Two of the six fasts kept: «يومان من ٦». "shawwal-done": all six.
            for i in 0..<(screen == "shawwal-done" ? 6 : 2) { state.toggleShawwalFast(i, hijriYear: 1448) }
        }
        if screen.hasPrefix("preramadan") {
            state = WirdState(goal: .daily(pages: 5))
            // The warm-up before a planned Ramadan khatmah, so Home shows «ختمة رمضان».
            settings.scheduledGoal = .khatmah(count: 1, start: start, end: start.adding(days: 28))
            for i in 0..<6 { let dd = day.adding(days: -6 + i); for _ in 0..<5 { state.markRead(page: page, day: dd); page += 1 } }
            for _ in 0..<3 { state.markRead(page: page, day: day); page += 1 }
            // The round's last page, read ahead of the skipped ones: the gap card under «ختمة رمضان».
            if screen == "preramadan-gap" { state.markRead(page: Quran.pageCount, day: day) }
        }

        settings.onboardingDone = !screen.hasPrefix("onboarding")
        settings.displayName = screen == "onboarding-join" ? "" : "عبدالله"
        // The face picked in setup. "onboarding-who-girl", "-grandpa", "-none" (passed over) and
        // "onboarding-you-none" (not picked yet) show the others; the family forms ask when there's none.
        let faces = ["onboarding-who": "mama", "onboarding-you": "mama", "onboarding-who-girl": "daughter", "onboarding-who-grandpa": "jadd"]
        settings.avatar = "son"
        if let face = faces[screen] { settings.avatar = face }
        if screen.hasSuffix("-none") || screen.hasPrefix("circle-") || screen == "onboarding-join" { settings.avatar = nil }
        settings.lockEnabled = screen != "lock-off"
        settings.prayerLock = screen == "lock-prayer"
        if screen.hasPrefix("reader-pages") || screen.hasPrefix("reader-dark-pages") { settings.readerLayoutChoice = .pages }
        if screen.hasPrefix("reader-dark") { settings.readerTheme = .night }      // the mushaf's own night page
        // "record-plus": the Plus record. The lock is Plus's, and so is a pause that locks; "lock-free": its page without Plus.
        settings.cantAffordGranted = screen.contains("-plus") && !screen.hasPrefix("onboarding-plus") || screen == "onboarding-lock"
            || ["lock", "pause"].contains { screen.hasPrefix($0) } && !screen.hasPrefix("lock-free")
        // "pause": six minutes into a 20-minute Asr pause; "pause-done": timeout without prayer confirmation;
        // "pause-night": the same at Isha, in the night theme; "pause-day" at Dhuhr; "pause-fajr" and
        // "pause-maghrib" just after those prayers.
        // "pause-late": fourteen minutes in; "pause-prayed": confirmed, the cards joined.
        let pauseSlots: [String: PrayerSlot] = ["pause": .asr, "pause-done": .asr, "pause-late": .asr, "pause-prayed": .asr, "pause-night": .isha, "pause-day": .dhuhr,
                                                "pause-fajr": .fajr, "pause-maghrib": .maghrib]
        if let slot = pauseSlots[screen] {
            var gone: TimeInterval = 6 * 60 + 17
            if screen == "pause-done" { gone = 21 * 60 }
            if screen == "pause-late" { gone = 14 * 60 }
            let pause = PrayerPause(slot: slot, start: now.addingTimeInterval(-gone), minutes: 20, locks: true, day: day)
            // Its time is up: it waits for an answer, as the app leaves it half a minute later.
            if screen == "pause-done" { settings.pendingPause = pause } else { settings.activePause = pause }
        }

        let me = "me"
        var names = [(me, "عبدالله", 12, 20, 11, "son"), ("m2", "أم خالد", 20, 20, 12, "mama"), ("m3", "أبو خالد", 20, 20, 9, "baba"),
                     ("m4", "نورة", 7, 20, 4, "daughter"), ("m5", "جدّي", 0, 20, 12, "jadd")]
        if screen.hasPrefix("circle-big") || screen.hasPrefix("khatmah-card-big") {
            names[3].5 = ""        // hasn't chosen a face: the first letter of the name
            names += [("m6", "جدّتي", 0, 0, 0, "jaddah"), ("m7", "خالد", 3, 10, 6, "son"),
                      ("m8", "سارة", 5, 5, 8, "daughter"), ("m9", "عبد الرحمن", 0, 10, 2, "son")]
        }
        if screen.hasPrefix("circle-alone") { names = [names[0]] }      // a house just made
        var members = names.map { CircleMember(id: $0.0, name: $0.1, todayPages: $0.2, todayTarget: $0.3, streak: $0.4, avatar: $0.5) }
        var khatmah = KhatmahSplit.assign(memberIDs: members.map(\.id))
        if screen.hasPrefix("circle-finished") || screen.hasPrefix("khatmah-card") {      // the round just read was dealt the same way
            for i in members.indices { members[i].finishedParts = khatmah.filter { $0.memberID == members[i].id }.map(\.juz) }
        }
        for i in khatmah.indices {
            let j = khatmah[i].juz
            khatmah[i].done = [1, 2, 3, 7, 8, 9, 10, 13, 14, 19, 20, 25, 26, 27].contains(j)
        }
        // "juz-help": my parts all read and part ٢٢ given back, so «أساعد» offers ٢٢ before
        // أم خالد's ١١. "juz-transfer": every part held, so it offers ١١ and asks to move it.
        // "circle-details-free": Details with the free part listed above the names.
        if screen == "juz-help" || screen == "juz-transfer" {
            for i in khatmah.indices where khatmah[i].memberID == me { khatmah[i].done = true }
        }
        // "circle-final-pending": all thirty read here, the last tick not yet accepted by the server. The card counts
        // thirty and announces no finish until it agrees.
        if screen.hasPrefix("circle-alone") || screen == "circle-finished" {
            for i in khatmah.indices { khatmah[i].done = false }
        }
        if screen == "circle-final-pending" {
            for i in khatmah.indices { khatmah[i].done = true }
        }
        if screen == "juz-help" || screen == "circle-details-free", let i = khatmah.firstIndex(where: { $0.juz == 22 }) {
            khatmah[i].memberID = nil
        }
        let circle = ReadingCircle(id: "demo", name: "عائلة أبي خالد", code: "K7Q2MXAF", members: members, khatmah: khatmah,
                                   khatmahsCompleted: screen.hasPrefix("circle-alone") ? 0 : 1, dedication: "ختمة لروح جدّتي رحمها الله")   // not جدّي: he reads with the family here

        var houses = [circle]
        // «بيوتي» in house settings. "circle-houses": Free, its one house. "circle-houses-plus-one":
        // Plus, one house. "circle-houses-plus": Plus with a second house to switch to. "-full":
        // at Plus's ten.
        if screen == "circle-houses-plus" || screen == "circle-houses-plus-full" {
            let others = ["بيت أهل أمي", "ختمة الأصدقاء", "بيت الجدّة", "ختمة العمل", "بيت الأخوال",
                          "ختمة الجيران", "بيت العمّات", "ختمة الحيّ", "بيت الأصهار"]
            for (i, name) in others.prefix(screen == "circle-houses-plus-full" ? 9 : 1).enumerated() {
                var other = ReadingCircle(id: "demo\(i + 2)", name: name, code: "", members: [members[0], members[1]],
                                          khatmah: KhatmahSplit.assign(memberIDs: [me, "m2"]))
                other.ownerID = me
                houses.append(other)
            }
        }
        return DemoScenario(now: now, state: state, settings: settings, circles: screen.hasPrefix("circle-empty") || ["circle-create", "circle-join", "onboarding-join"].contains(screen) ? [] : houses)
    }
}
