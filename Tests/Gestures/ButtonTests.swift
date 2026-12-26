import XCTest

/// Every button pressed the way a person would, and its answer looked for on the screen. The prayer pause's back button
/// was dead and no screenshot could show it: an unseen part of a painting lay over it.
///
/// Nothing here leaves the app, buys, shares, deletes or asks iOS for a permission. Screens open with "+ship": as in
/// the first release, without the lock. CI runs them on their own switch, `-f buttons=true`.
final class ButtonTests: XCTestCase {
    private var app: XCUIApplication!

    /// As in GestureTests: a build machine's first launch is slow, and swallows the first touch.
    override class func setUp() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshot", "home+ship"]
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        sleep(4)
        app.terminate()
    }

    override func setUp() {
        // After a dead button there is nothing left to press.
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: Finding

    private func open(_ screen: String) {
        app.launchArguments = ["-screenshot", screen + "+ship"]
        app.launch()
    }

    private func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    private func button(starting words: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
    }

    private func button(saying words: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    private func text(_ label: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// Of any kind: slower to find, for what is neither a button nor plain text.
    private func anything(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func anything(saying words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    /// A menu that shows its choice: iOS says it in the button's name or as its value.
    private func menu(showing choice: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ OR value == %@", choice, choice)).firstMatch
    }

    /// What lies under a sheet is still there to be found, sometimes by the same words: the one in front.
    private func inFront(_ kind: XCUIElementQuery, _ label: String) -> XCUIElement? {
        var found: XCUIElement?
        _ = soon {
            found = kind.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex.first { $0.isHittable }
            return found != nil
        }
        return found
    }

    private func verse(_ n: String) -> XCUIElement { button(starting: "الآية \(n)،") }

    // MARK: Pressing and looking

    /// Asked again and again: one look takes a second or more on a slow build machine.
    private func soon(within s: TimeInterval = 20, _ answer: () -> Bool) -> Bool {
        // Three looks at least: on a slow build machine one has taken 45 seconds.
        let until = Date().addingTimeInterval(s)
        var looks = 1
        while !answer() {
            if Date() > until, looks >= 3 { return false }
            looks += 1
            usleep(200_000)
        }
        return true
    }

    /// A touch where the control stands, as a finger does it: whatever lies over it takes the touch, and then what the
    /// press should have done doesn't come, which every test looks for. (`isHittable` isn't asked: on iOS 27 it says no
    /// to controls that answer a finger perfectly well.) It waits for the control to be there, on the
    /// screen and standing still. A question to the app takes half a second, on an old build machine two, so few are asked.
    private func press(_ control: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        var seen = false, last = CGRect.null
        guard soon(within: 40, {
            seen = control.exists
            guard seen else { return false }
            // By its middle: iOS gives now a row's frame, now what is in it.
            let now = control.frame, still = abs(now.midX - last.midX) < 1 && abs(now.midY - last.midY) < 1
            last = now
            return still && !now.isEmpty && app.frame.contains(CGPoint(x: now.midX, y: now.midY))
        }) else {
            return XCTFail(seen ? "\(name) never stands still on the screen" : "\(name) is not on the screen", file: file, line: line)
        }
        print("PRESS \(name) at \(last)")
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// Two quick taps in the same place, as an impatient thumb does it: the second must not press what the first brought.
    private func pressTwice(_ control: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        appears(control, "\(name) is not on the screen", file: file, line: line)
        sleep(1)
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).doubleTap()
    }

    /// For an undo that stays only ten seconds: a slow machine could spend them on the questions `press` asks.
    private func hurry(_ undo: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(soon { undo.exists }, "\(name) is not on the screen", file: file, line: line)
        undo.tap()
    }

    private func appears(_ thing: XCUIElement, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        if soon({ thing.exists }) { return }
        // What was there instead, by the names it goes by.
        print("ON THE SCREEN\n" + app.debugDescription)
        XCTFail(said, file: file, line: line)
    }

    private func goes(_ thing: XCUIElement, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(soon { !thing.exists }, said, file: file, line: line)
    }

    private func becomes(_ thing: XCUIElement, _ value: String, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(soon { thing.exists && thing.value as? String == value }, said, file: file, line: line)
    }

    private func isChosen(_ thing: XCUIElement, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(soon { thing.exists && thing.isSelected }, said, file: file, line: line)
    }

    /// Sheets have no ✕: this one is pulled down by its title. `inside` is something only the sheet has.
    private func pullDown(_ title: String, _ inside: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let title = inFront(app.staticTexts, title) else {
            return XCTFail("\(name) has no title in sight to pull it down by", file: file, line: line)
        }
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)),
                   withVelocity: .fast, thenHoldForDuration: 0)
        goes(inside, "\(name) closes when it is pulled down", file: file, line: line)
    }

    /// Scrolls down to it, until all of it stands above `foot` (Home's floating button, or the end of the screen).
    private func bring(_ thing: XCUIElement, above foot: CGFloat? = nil, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        _ = soon(within: 3) { thing.exists }       // the page it is on may still be opening
        let foot = foot ?? app.frame.height * 0.92
        for _ in 0..<10 {
            if thing.exists, thing.frame.maxY <= foot, thing.frame.minY >= app.frame.height * 0.06 { return }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36)),
                       withVelocity: .default, thenHoldForDuration: 0.2)
        }
        XCTFail("\(name) can't be scrolled into sight", file: file, line: line)
    }

    /// A switch pressed twice: over, and back as it was.
    private func flip(_ label: String, over: () -> Void = {}, file: StaticString = #filePath, line: UInt = #line) {
        let toggle = app.switches[label].firstMatch, name = "the switch «\(label)»"
        bring(toggle, name, file: file, line: line)
        let before = toggle.value as? String
        for _ in 1...2 {
            let was = toggle.value as? String
            // Should its words be part of it, only the knob answers, at the left end of the row.
            let wide = toggle.frame.width
            toggle.coordinate(withNormalizedOffset: CGVector(dx: wide > 90 ? 32 / wide : 0.5, dy: 0.5)).tap()
            XCTAssertTrue(soon { toggle.exists && toggle.value as? String != was }, "\(name) doesn't turn", file: file, line: line)
            if was == before { over() }
        }
        XCTAssertEqual(toggle.value as? String, before, "\(name) is back as it was", file: file, line: line)
    }

    /// The tabs' names are drawn in their pictures; should iOS not say them, their order will do.
    private func goTo(_ tab: String, place: Int, file: StaticString = #filePath, line: UInt = #line) {
        appears(app.tabBars.firstMatch, "the tab bar is not on the screen", file: file, line: line)
        let named = app.tabBars.buttons[tab].firstMatch
        press(named.exists ? named : app.tabBars.buttons.element(boundBy: place), "the tab «\(tab)»", file: file, line: line)
    }

    private func goHome(file: StaticString = #filePath, line: UInt = #line) { goTo("الرئيسية", place: 0, file: file, line: line) }

    /// A prayer's column, then the «+» under the five and the «−».
    private func stepPages(after prayer: String, more: () -> Void = {}, file: StaticString = #filePath, line: UInt = #line) {
        let row = anything("بعد \(prayer)")
        appears(row, "the pages after \(prayer) are not on the screen", file: file, line: line)
        let before = row.value as? String
        press(row, "the column of \(prayer)", file: file, line: line)
        XCTAssertTrue(soon { row.isSelected }, "\(prayer) is the one that changes", file: file, line: line)
        press(button("صفحة أكثر"), "the + under the prayers", file: file, line: line)
        XCTAssertTrue(soon { row.exists && row.value as? String != before }, "the + after \(prayer) adds a page", file: file, line: line)
        more()
        press(button("صفحة أقل"), "the − under the prayers", file: file, line: line)
        becomes(row, before ?? "", "the − after \(prayer) takes it back", file: file, line: line)
    }

    /// The first page about Plus, by its button.
    private var plusPage: XCUIElement { button(saying: "أيام مجانًا") }
    private let plusTitle = "لتكتمل ختمتك"

    /// An invitation pressed in WhatsApp while something was left open here: the form comes, with the code in it.
    func testPressingAnInvitationWithTheRecordOpen() {
        open("home")
        let year = button(starting: "سنتك شهرًا بشهر"), code = app.textFields["رمز الدعوة"].firstMatch
        press(button(saying: "متتال"), "the streak on Home")
        appears(year, "the streak opens the record")
        app.open(URL(string: "khatmatalbait://join/K7Q2MXAF")!)
        appears(code, "the invitation opens the form")
        becomes(code, "K7Q2 MXAF", "with its code")
        goes(year, "and the record is gone")
    }

    // MARK: Home

    /// The owner's copy can open any page by hand (`TestDesk`): one is chosen, it opens, and the tab at the edge leads back
    /// to the list.
    func testTryingAScreenByHand() {
        open("settings-desk")
        for (name, sign) in [("Setup, from the first page", "لنبدأ"), ("The lock, on", "القفل")] {
            if name.hasPrefix("Setup") { press(button(starting: "Try every screen"), "the row in the settings") }
            press(button(name), "«\(name)» in the list")
            appears(anything(saying: sign), "\(name) has opened")
            press(button("Back to my own app"), "the way back")
            appears(button("Setup, from the first page"), "the list is there for the next one")
        }
    }

    func testPressingEveryTab() {
        open("home")
        goTo("العائلة", place: 1)
        appears(button("إعدادات البيت"), "the family tab opens")
        goTo("المصحف", place: 2)
        appears(button("الفهرس"), "the mushaf's tab opens")
        goHome()
        appears(button(starting: "قراءة اليوم"), "the Home tab comes back")
        goes(button("الفهرس"), "the mushaf makes way for Home")
    }

    /// The tab itself, not Home's button: after every launch it opened at al-Fatiha.
    func testPressingTheMushafsTabOpensWhereReadingStopped() {
        open("home")
        let card = button(starting: "قراءة اليوم")
        appears(card, "Home is up")
        goTo("المصحف", place: 2)
        goes(card, "the mushaf takes Home's place")
        // Twelve days read as planned and twelve pages of today's: page 244.
        appears(anything(saying: "سورة يوسف"), "the mushaf's tab opens where the reading stopped")
    }

    func testPressingTheGear() {
        open("home")
        let inside = button(starting: "الهدف")
        for _ in 1...2 {
            press(button("الإعدادات"), "the gear on Home")
            appears(inside, "the gear on Home opens settings")
            pullDown("الإعدادات", inside, "settings")
        }
    }

    func testPressingTheStreak() {
        open("home")
        let streak = button(saying: "متتال"), year = button(starting: "سنتك شهرًا بشهر")
        press(streak, "the streak on Home")
        press(year, "the year's row in the record")
        appears(plusPage, "the year's row opens the page about Plus")
        pullDown(plusTitle, plusPage, "the page about Plus")
        pullDown("سجلّك", year, "the record")
        press(streak, "the streak on Home, a second time")
        appears(year, "the streak opens the record a second time")
    }

    func testPressingTodaysReading() {
        open("home")
        let index = button("الفهرس")
        press(button(starting: "قراءة اليوم"), "today's reading on Home")
        appears(index, "today's reading opens the mushaf")
        goHome()
        goes(index, "Home comes back")
        press(button("متابعة القراءة"), "Home's big button")
        appears(index, "Home's big button opens the mushaf")
    }

    func testPressingTheNextPrayer() {
        open("home-t2130")
        press(button(starting: "الفجر بعد"), "the next prayer, over the five on Home")
        let title = text("مواقيت اليوم")
        appears(title, "the prayer times open")
        pullDown("مواقيت اليوم", title, "the prayer times")
    }

    func testPressingAPrayer() {
        open("home-t2000")       // Isha came ten minutes ago and isn't ticked
        let isha = button(starting: "العشاء "), reading = button("متابعة القراءة"), pause = button(starting: "وقفة")
        appears(pause, "Home's big button offers the pause before Isha is ticked")
        press(isha, "Isha's picture on Home")
        becomes(isha, "سُجّلت الصلاة", "a press on Isha's picture ticks it")
        appears(reading, "with Isha ticked, Home's big button goes on to the reading")
        // Its name under the picture answers a press too.
        isha.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)).tap()
        becomes(isha, "وقتها الآن", "a press on Isha's name unticks it")
        appears(pause, "with Isha unticked, Home's big button offers the pause again")
        // Without the lock a pause is only a timer: an hour and a half later the reading comes first.
        open("home-t2130")
        appears(reading, "long after the call, Home's big button goes on to the reading")
    }

    func testPressingAPrayerBeforeItsTime() {
        open("home")       // 17:05: Isha is still to come
        let isha = button(starting: "العشاء "), log = button("تسجيلها الآن"), prayed = "سُجّلت الصلاة"
        press(isha, "Isha on Home, before its time")
        appears(log, "a prayer before its time asks first")
        // Where iOS shows the question as a bubble it leaves «إلغاء» out: a press beside it is the way back.
        let cancel = button("إلغاء")
        if cancel.exists { cancel.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap() }
        goes(log, "the question about an early prayer can be left")
        XCTAssertNotEqual(isha.value as? String, prayed, "leaving the question ticks nothing")
        press(isha, "Isha on Home, a second time")
        press(log, "«تسجيلها الآن»")
        becomes(isha, prayed, "«تسجيلها الآن» ticks the prayer")
        press(isha, "Isha, ticked")
        XCTAssertTrue(soon { isha.exists && isha.value as? String != prayed }, "a ticked prayer unticks without a question")
    }

    func testPressingHomesLowerCards() {
        open("home")
        let main = button("متابعة القراءة")
        appears(main, "Home's big button is not on the screen")
        let floats = main.frame.minY
        let house = button(saying: "عائلة أبي خالد")
        bring(house, above: floats, "the family's card")
        press(house, "the family's card on Home")
        appears(button("إعدادات البيت"), "the family's card opens the family tab")
    }

    func testPressingTheLaterFinish() {
        open("home-behind")
        let later = button(starting: "تمديد الختمة حتى"), undo = button("تراجُع")
        let main = button("متابعة القراءة")
        appears(main, "Home's big button is not on the screen")
        bring(later, above: main.frame.minY, "the offer of a later finish")
        let offer = later.label
        press(later, "the offer of a later finish on Home")
        hurry(undo, "«تراجُع» after moving the finish")
        XCTAssertTrue(soon { later.exists && later.label == offer }, "«تراجُع» brings the finish back to its day")
    }

    /// It lies over the whole app, and what is under it answers no touch until it has gone.
    func testPressingTheWaysOnFromAFinishedKhatmah() {
        for way in ["العودة إلى الرئيسية", "بدء ختمة جديدة"] {
            open("completion-khatmah")
            let title = text("تمّت الختمة، تقبّل الله")
            appears(title, "the finished khatmah's page is not on the screen")
            // Where Home's gear is, and the middle of its page.
            for spot in [CGVector(dx: 0.11, dy: 0.105), CGVector(dx: 0.5, dy: 0.5)] {
                app.coordinate(withNormalizedOffset: spot).tap()
            }
            XCTAssertFalse(button(starting: "الهدف").waitForExistence(timeout: 2), "Home answered from under the page")
            XCTAssertTrue(title.exists, "a touch on the page doesn't close it")
            press(button(way), "«\(way)» on the finished khatmah's page")
            goes(title, "«\(way)» leaves the finished khatmah's page")
            if way == "بدء ختمة جديدة" {
                appears(anything(saying: "، صفحة ١"), "the mushaf opens at its first page")
            } else {
                press(button("الإعدادات"), "the gear on Home, after «\(way)»")
                appears(button(starting: "الهدف"), "Home answers again after «\(way)»")
            }
        }
    }

    /// What VoiceOver asks before it lets a finger rest on something. iOS 27 answered no for the whole app, though
    /// every press got through.
    func testMainControlsCanBeTouched() {
        for (screen, names) in [("home", ["الإعدادات", "متابعة القراءة"]), ("reader", ["الفهرس", "إعدادات القراءة"]),
                                ("circle", ["إعدادات البيت"]), ("onboarding-welcome", ["لنبدأ"])] {
            open(screen)
            for name in names {
                let control = button(name)
                appears(control, "«\(name)» is not on \(screen)")
                XCTAssertTrue(soon { control.isHittable }, "«\(name)» on \(screen) can't be touched")
            }
            XCTAssertFalse(text("ا").exists, "a stray letter would be read out on \(screen)")
        }
    }

    /// A widget or a reminder pressed while a sheet is open: the sheet goes, and still opens afterwards.
    func testPressingAWidgetWithTheRecordOpen() {
        open("home")
        let streak = button(saying: "متتال"), year = button(starting: "سنتك شهرًا بشهر")
        press(streak, "the streak on Home")
        appears(year, "the streak opens the record")
        app.open(URL(string: "khatmatalbait://read")!)
        goes(year, "the record makes way for what the widget opens")
        press(button("الفهرس"), "the index in the mushaf, after the widget")
        appears(text("الفهرس"), "the mushaf answers after the widget")
        app.open(URL(string: "khatmatalbait://today")!)
        press(streak, "the streak on Home, after the widgets")
        appears(year, "the record opens again after the widgets")
    }

    // MARK: Settings

    /// The demo opens them by itself, a moment after Home.
    private func openSettings(file: StaticString = #filePath, line: UInt = #line) {
        open("settings")
        appears(button(starting: "الهدف"), "settings open", file: file, line: line)
    }

    func testPressingTheGoal() {
        openSettings()
        let goal = button(starting: "الهدف"), daily = button(starting: "قراءة يومية ثابتة")
        press(goal, "the goal in settings")
        press(button("ختمتان"), "two khatmahs, in the goals")
        goes(daily, "choosing a goal closes the goals")
        XCTAssertTrue(soon { goal.exists && goal.label.contains("ختمتان") }, "settings show the goal chosen")
        press(goal, "the goal in settings, a second time")
        press(daily, "the daily goal, in the goals")
        stepPages(after: "الظهر")
        pullDown("صفحات كل صلاة", anything("بعد الظهر"), "the pages after each prayer")
        pullDown("الهدف", daily, "the goals")
        XCTAssertTrue(soon { goal.exists && goal.label.contains("يوميًا") }, "settings show the daily goal")
    }

    /// The row that opens Plus goes once Plus is on, and took the page along before «تمّ» could be pressed.
    func testPressingPlusForFreeFromSettings() {
        openSettings()
        let row = button(saying: "ختمة البيت بلس"), done = button("تمّ")
        press(row, "Plus in settings")
        press(plusPage, "the button on Plus's first page")
        press(button("لا أستطيع الدفع الآن"), "«لا أستطيع الدفع الآن»")
        press(button("تفعيل بلس مجانًا"), "«تفعيل بلس مجانًا»")
        appears(done, "Plus is on, and its page still says so")
        press(done, "«تمّ»")
        goes(row, "settings no longer offer Plus")
        appears(button(starting: "سجلّك"), "settings are still there under it")
    }

    func testPressingTheRowsForPlusAndTheRecord() {
        openSettings()
        press(button(saying: "ختمة البيت بلس"), "Plus in settings")
        appears(plusPage, "Plus's row opens its page")
        pullDown(plusTitle, plusPage, "the page about Plus")
        let year = button(starting: "سنتك شهرًا بشهر")
        press(button(starting: "سجلّك"), "the record in settings")
        appears(year, "the record's row opens it")
        pullDown("سجلّك", year, "the record")
    }

    func testPressingThePagesOfEachPrayer() {
        openSettings()
        let pages = button("صفحات كل صلاة")
        flip("تقسيم الصفحات على الصلوات", over: {
            self.goes(pages, "with the pages no longer shared out, their row goes")
        })
        press(pages, "the pages of each prayer in settings")
        stepPages(after: "الظهر")
        pullDown("صفحات كل صلاة", anything("بعد الظهر"), "the pages after each prayer")
    }

    func testPressingTheDaysStartAndItsRest() {
        openSettings()
        let fajr = menu(showing: "بعد الفجر")
        bring(fajr, "when the new day begins")
        press(fajr, "when the new day begins, in settings")
        press(button("منتصف الليل"), "«منتصف الليل» in the menu")
        goes(fajr, "the menu closes on the new choice")
        appears(menu(showing: "منتصف الليل"), "settings show when the new day begins")
        flip("استراحة اليوم")
    }

    func testTrialSwitches() {
        openSettings()
        let names = ["trial styled", "trial plain", "تذكير بالصلوات"]
        for n in names { bring(app.switches[n].firstMatch, n) }
        for round in 1...60 {
            for n in names {
                let toggle = app.switches[n].firstMatch, was = toggle.value as? String, wide = toggle.frame.width
                print("PRESS \(round) \(n) was \(was ?? "-") at \(Date().timeIntervalSince1970)")
                toggle.coordinate(withNormalizedOffset: CGVector(dx: wide > 90 ? 32 / wide : 0.5, dy: 0.5)).tap()
                var now = toggle.value as? String; let until = Date().addingTimeInterval(5)
                while now == was, Date() < until { usleep(200_000); now = toggle.value as? String }
                if now == was { print("MISS \(round) \(n) at \(Date().timeIntervalSince1970)") }
            }
        }
    }

    /// In a demo the reminders' switches never ask iOS for its permission.
    func testPressingTheReminders() {
        openSettings()
        flip("تذكير بالصلوات")
        flip("تذكير بالقراءة")
        flip("تذكير بالقيام", over: {
            self.appears(self.anything(saying: "وقت التذكير"), "the night reminder shows its time")
        })
    }

    func testPressingTheCity() {
        openSettings()
        let city = button(starting: "المدينة")
        bring(city, "the city")
        press(city, "the city in settings")
        press(button("جدة"), "Jeddah, in the cities")
        goes(button("مكة المكرمة"), "choosing a city closes the list")
        XCTAssertTrue(soon { city.exists && city.label.contains("جدة") }, "settings show the city chosen")
    }

    func testPressingHowTheTimesAreWorkedOut() {
        openSettings()
        let row = button(starting: "حساب المواقيت")
        bring(row, "how the times are worked out")
        press(row, "how the times are worked out, in settings")
        flip("العصر حسب المذهب الحنفي")
        press(menu(showing: "تلقائية"), "the method's menu")
        press(button("قطر"), "«قطر» in the method's menu")
        appears(menu(showing: "قطر"), "the method chosen shows")
        // The Hijri date's − and +, one on each half.
        let hijri = app.steppers.firstMatch, unchanged = text("بلا تعديل")
        appears(hijri, "the Hijri date's − and + are not on the screen")
        hijri.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)).tap()
        goes(unchanged, "one half of the Hijri date's − and + moves it")
        hijri.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5)).tap()
        appears(unchanged, "the other half moves it back")
        pullDown("حساب المواقيت", hijri, "how the times are worked out")
    }

    /// A simulator has no mail app, like a phone without one set up: the address itself comes, to be copied.
    private func leavesTheAddress(file: StaticString = #filePath, line: UInt = #line) {
        let address = text("hi@solry.me")
        appears(address, "the address is shown", file: file, line: line)
        press(button("نسخ العنوان"), "«نسخ العنوان» under the address", file: file, line: line)
        goes(address, "copying the address closes it", file: file, line: line)
    }

    func testPressingToWriteToUs() {
        openSettings()
        let row = button(starting: "تواصل معنا")
        bring(row, "the way to write to us")
        press(row, "«تواصل معنا» in settings")
        leavesTheAddress()
        press(row, "«تواصل معنا», a second time")
        press(button("إلغاء"), "«إلغاء» under the address")
        goes(text("hi@solry.me"), "the address can be left")
    }

    func testPressingTheFaceTheSkyAndTheWidgets() {
        openSettings()
        let face = button(starting: "صورتك"), girl = button("بنت")
        bring(face, "your picture")
        press(face, "your picture in settings")
        press(girl, "the girl's picture")
        isChosen(girl, "the picture pressed is the one chosen")
        pullDown("صورتك", girl, "the pictures")
        flip("مشهد الرئيسية حسب مواقيت الصلاة")
        let widgets = button(starting: "أدوات الشاشة"), inside = text("على الشاشة الرئيسية")
        bring(widgets, "the widgets")
        press(widgets, "the widgets in settings")
        appears(inside, "the widgets' row opens their page")
        pullDown("أدوات الشاشة", inside, "the widgets' page")
    }

    // MARK: The mushaf

    /// The card at the top, which names the page.
    private func isOnPage(_ n: String, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        appears(anything(saying: "، صفحة \(n)"), said, file: file, line: line)
    }

    func testPressingASuraInTheIndex() {
        open("reader")
        let title = text("الفهرس")
        press(button("الفهرس"), "the index in the mushaf")
        press(button(saying: "سورة الرعد"), "Ar-Ra'd in the index")
        goes(title, "choosing a sura closes the index")
        isOnPage("٢٤٩", "the mushaf opens at the sura chosen")
        press(button(starting: "بِسْمِ"), "the basmala's card")
        becomes(verse("١"), "الآية الحالية", "the basmala's card moves on to the first verse")
    }

    func testPressingAPartInTheIndex() {
        open("reader")
        let title = text("الفهرس")
        press(button("الفهرس"), "the index in the mushaf")
        press(app.segmentedControls.buttons["الأجزاء"].firstMatch, "«الأجزاء» in the index")
        press(button(saying: "الجزء ١٥"), "the fifteenth part in the index")
        goes(title, "choosing a part closes the index")
        isOnPage("٢٨٢", "the mushaf opens at the part chosen")
    }

    func testPressingAPageFoundInTheIndex() {
        open("reader")
        let title = text("الفهرس"), field = app.textFields.firstMatch, none = anything(saying: "لا نتائج")
        press(button("الفهرس"), "the index in the mushaf")
        press(field, "the index's search")
        field.typeText("9999")
        appears(none, "a page that isn't there says so")
        press(button("مسح"), "the search's ✕")
        goes(none, "the search's ✕ clears it")
        appears(button(saying: "سورة يوسف"), "the suras come back")
        press(field, "the index's search, a second time")
        field.typeText("293")
        press(button(saying: "صفحة ٢٩٣"), "page 293 in the index")
        goes(title, "choosing a page closes the index")
        isOnPage("٢٩٣", "the mushaf opens at the page chosen")
    }

    func testPressingTheIndexPageByPage() {
        open("reader-pages")
        let title = text("الفهرس")
        press(button("الفهرس"), "the index over the mushaf's pages")
        press(button(saying: "سورة الرعد"), "Ar-Ra'd in the index")
        goes(title, "choosing a sura closes the index")
        isOnPage("٢٤٩", "the pages turn to the sura chosen")
    }

    func testPressingTheMushafsThemesAndSize() {
        open("reader")
        let slider = app.sliders.firstMatch
        press(button("إعدادات القراءة"), "the mushaf's settings")
        for theme in ["ليلي", "ورقي", "تلقائي"] {
            let choice = app.segmentedControls.buttons[theme].firstMatch
            press(choice, "the theme «\(theme)»")
            isChosen(choice, "the theme «\(theme)» is the one chosen")
        }
        // The size, 25 between 19 and 36: a little over a third of the way from the right, where Arabic begins.
        let size = slider.value as? String
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.63, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: slider.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5)))
        XCTAssertTrue(soon { slider.exists && slider.value as? String != size }, "the slider changes the size of the text")
        pullDown("إعدادات القراءة", slider, "the mushaf's settings")
    }

    func testPressingTheMushafsTwoLayouts() {
        open("reader")
        let settings = button("إعدادات القراءة"), slider = app.sliders.firstMatch, verses = button("الآيات المقروءة")
        let current = app.buttons.matching(NSPredicate(format: "value == %@", "الآية الحالية")).firstMatch
        appears(current, "the mushaf opens verse by verse")
        press(settings, "the mushaf's settings")
        press(app.segmentedControls.buttons["صفحات المصحف"].firstMatch, "«صفحات المصحف»")
        XCTAssertTrue(verses.exists, "the list of verses read stays, and the sheet its height")
        pullDown("إعدادات القراءة", slider, "the mushaf's settings")
        goes(current, "the mushaf changes to whole pages")
        press(settings, "the mushaf's settings, over its pages")
        press(app.segmentedControls.buttons["آيةً آيةً"].firstMatch, "«آيةً آيةً»")
        pullDown("إعدادات القراءة", slider, "the mushaf's settings, a second time")
        appears(current, "the mushaf goes back to its verses")
    }

    func testPressingTheVersesRead() {
        open("reader")
        let first = button("إلغاء تسجيل الآية ١"), second = button("إلغاء تسجيل الآية ٢")
        press(button("إعدادات القراءة"), "the mushaf's settings")
        press(button("الآيات المقروءة"), "the verses read, in the mushaf's settings")
        press(first, "the arrow beside the first verse read")
        goes(first, "its arrow takes the first verse off the list")
        pullDown("الآيات المقروءة", second, "the verses read")
    }

    func testPressingAndHoldingAVerse() {
        open("reader")
        let card = verse("٧٣"), copy = button("نسخ الآية"), mark = button("تمّت قراءتها")
        appears(card, "the verse being read is not on the screen")
        card.press(forDuration: 1.3)
        press(copy, "«نسخ الآية» in the verse's menu")
        goes(copy, "copying closes the verse's menu")
        XCTAssertTrue(card.exists, "copying a verse doesn't mark it")
        card.press(forDuration: 1.3)
        press(mark, "«تمّت قراءتها» in the verse's menu")
        goes(card, "«تمّت قراءتها» marks the verse read")
        press(button("إلغاء تسجيل الآية ٧٣"), "the slot the verse left")
        appears(card, "the slot brings the verse back")
    }

    func testPressingALaterVerse() {
        open("reader")
        let later = verse("٧٤")
        becomes(verse("٧٣"), "الآية الحالية", "the reading starts at verse 73")
        appears(later, "a verse still waiting is not on the screen")
        later.press(forDuration: 1.3)
        press(button("القراءة من هنا"), "«القراءة من هنا» in a waiting verse's menu")
        becomes(later, "الآية الحالية", "it moves the reading there")
        XCTAssertFalse(button("إلغاء تسجيل الآية ٧٣").exists, "and marks nothing")
        press(button("العودة إلى الآية ٧٣"), "the slot of the verse passed over")
        becomes(verse("٧٣"), "الآية الحالية", "it leads back to it")
    }

    func testPressingTheNextSuraAndReadingItAgain() {
        open("reader-suradone")
        press(button(saying: "السورة التالية"), "the next sura, after al-Fatiha")
        let place = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "سورة البقرة", "، صفحة")).firstMatch
        appears(place, "the next sura opens")
        press(button("قراءة السورة من جديد"), "«قراءة السورة من جديد»")
        appears(verse("١"), "the sura's verses come back to be read again")
        appears(button("الفهرس"), "with the card over them")
        XCTAssertTrue(app.tabBars.firstMatch.exists, "and the tab bar under them")
    }

    /// Al-Kahf on a Friday takes the bookmark along; its last page offers the khatmah's place back.
    func testPressingTheWayBackToTheKhatmah() {
        open("reader-friday")
        press(button("العودة إلى سورة هود"), "the way back, after al-Kahf")
        appears(anything(saying: "، صفحة ٢٣٢"), "the mushaf opens where the khatmah was")
    }

    func testPressingTheWayBackFromAMovedPart() {
        open("reader-family-moved")
        press(button("العودة إلى العائلة"), "«العودة إلى العائلة» in the mushaf")
        appears(button("التفاصيل"), "the family tab opens")
    }

    // MARK: The family

    func testPressingTheEmptyFamilysTwoButtons() {
        open("circle-empty")
        let form = anything("اسم البيت"), join = button("الانضمام")
        press(button("إنشاء البيت"), "«إنشاء البيت» on the empty family tab")
        appears(form, "the form for a new house opens")
        pullDown("بيت جديد", form, "the form for a new house")
        press(button("عندي رمز"), "«عندي رمز» on the empty family tab")
        appears(join, "the page for a code opens")
        XCTAssertFalse(join.isEnabled, "«الانضمام» waits for a code")
        pullDown("عندي رمز", join, "the page for a code")
    }

    /// In a demo a house is made on the phone alone.
    func testPressingUntilAHouseIsMade() {
        open("circle-empty")
        press(button("إنشاء البيت"), "«إنشاء البيت» on the empty family tab")
        appears(anything("اسم البيت"), "the form for a new house opens")
        let boy = button("ولد")
        press(boy, "the boy's picture in the form")
        isChosen(boy, "the picture pressed is the one chosen")
        // The page under the form has a button of the same name.
        guard let create = inFront(app.buttons, "إنشاء البيت") else { return XCTFail("«إنشاء البيت» in the form is out of sight") }
        press(create, "«إنشاء البيت» in the form")
        appears(text("البيت جاهز، وينتظر أهله"), "the new house opens")
    }

    func testPressingAHousesDetails() {
        open("circle")
        let main = button("قراءة الجزء ٤"), title = text("أهل البيت"), read = button("قراءة الجزء")
        appears(main, "the family's big button is not on the screen")
        let floats = main.frame.minY
        let details = button("التفاصيل"), me = button("أنت")
        bring(details, above: floats, "«التفاصيل»")
        press(details, "«التفاصيل» on the family tab")
        press(anything("أجزاؤك"), "«أجزاؤك» in the details")
        press(button("الجزء ١"), "your first part, in the details")
        press(button("تراجُع"), "«تراجُع» on a part already read")
        appears(read, "the part is open to be read again")
        pullDown("الجزء ١", read, "the part's sheet")
        bring(me, above: floats, "your own face")
        press(me, "your own face on the family tab")
        appears(title, "a face opens the details")
        pullDown("أهل البيت", title, "the details")
    }

    func testPressingAPartsButtons() {
        open("circle")
        let fifth = button("قراءة الجزء ٥")
        press(button("قراءة الجزء ٤"), "the family's big button")
        press(button("قرأتُه من المصحف الورقي"), "«قرأتُه من المصحف الورقي» on the part's sheet")
        appears(fifth, "the part counts as read, and the next one is offered")
        press(fifth, "the family's big button, for the next part")
        press(button("أتركه لغيري"), "«أتركه لغيري» on the part's sheet")
        press(button("أتولّى هذا الجزء"), "«أتولّى هذا الجزء», once the part is free")
        press(button("قراءة الجزء"), "«قراءة الجزء», once the part is yours again")
        appears(anything(saying: "الجزء ٥ من الختمة المشتركة"), "the mushaf opens at the part")
    }

    func testPressingTheOfferToHelp() {
        open("juz-help")
        let take = button("أتولّى هذا الجزء"), help = button("أساعد")
        // The demo opens the part by itself.
        if soon(within: 8, { take.exists }) { pullDown("الجزء ٢٢", take, "the part's sheet") }
        appears(help, "the offer to help is not on the family tab")
        bring(help, "«أساعد»")
        press(help, "«أساعد» on the family tab")
        press(take, "«أتولّى هذا الجزء» on the part's sheet")
        appears(button("قراءة الجزء"), "the part is yours")
    }

    func testPressingToTakeARelativesPart() {
        open("juz-transfer")       // the question opens by itself
        press(button("نقل الجزء إليّ"), "«نقل الجزء إليّ» in the question")
        appears(button("قراءة الجزء"), "the relative's part is yours")
    }

    func testPressingAHousesSettings() {
        open("circle")
        let leave = button(starting: "مغادرة البيت"), join = button("الانضمام")
        press(button("إعدادات البيت"), "the gear on the family tab")
        appears(leave, "the house's settings open")
        press(button("إنشاء بيت جديد"), "«إنشاء بيت جديد» in the house's settings")
        appears(plusPage, "a second house opens the page about Plus")
        pullDown(plusTitle, plusPage, "the page about Plus")
        press(button("عندي رمز"), "«عندي رمز» in the house's settings")
        appears(join, "the page for a code opens")
        goes(leave, "in place of the house's settings")
        pullDown("عندي رمز", join, "the page for a code")
    }

    func testPressingToReportAName() {
        open("circle")       // a house someone else runs
        let report = button(starting: "الإبلاغ عن اسم أو إهداء مسيء"), name = button("اسم في البيت: نورة")
        press(button("إعدادات البيت"), "the gear on the family tab")
        bring(report, "the way to report a name")
        press(report, "the way to report a name, in the house's settings")
        appears(name, "a report asks whose name it is about")
        XCTAssertTrue(button("اسم البيت: عائلة أبي خالد").exists, "or whether it is the house's")
        XCTAssertTrue(button("الإهداء: ختمة لروح جدّتي رحمها الله").exists, "or its dedication")
        press(name, "a name to report")
        leavesTheAddress()
    }

    /// Made up, and on the list of refused words so that none of those has to stand here (`NameFilter`).
    private let refusedWord = "x7x7x7"
    private var refusal: XCUIElement { text("يُرجى اختيار اسم آخر.") }

    func testPressingToMakeAHouseWithARefusedName() {
        open("circle-empty")
        press(button("إنشاء البيت"), "«إنشاء البيت» on the empty family tab")
        let house = app.textFields["اسم البيت"].firstMatch
        press(house, "the house's name in the form")
        house.typeText(refusedWord + "\n")
        guard let create = inFront(app.buttons, "إنشاء البيت") else { return XCTFail("«إنشاء البيت» in the form is out of sight") }
        press(create, "«إنشاء البيت» in the form, with a refused name")
        appears(refusal, "the form asks for another name")
        XCTAssertTrue(house.exists, "and stays")
        press(house, "the house's name, a second time")
        house.typeText("8\n")
        goes(refusal, "another name takes the refusal away")
        guard let again = inFront(app.buttons, "إنشاء البيت") else { return XCTFail("«إنشاء البيت» is out of sight, with another name") }
        press(again, "«إنشاء البيت» in the form, with another name")
        appears(text("البيت جاهز، وينتظر أهله"), "the new house opens")
    }

    func testPressingToJoinWithARefusedName() {
        open("home")
        app.open(URL(string: "khatmatalbait://join/K7Q2MXAF")!)
        let name = app.textFields["اسمك كما يراه أهلك"].firstMatch
        press(name, "your name in the form for a code")
        name.typeText(" \(refusedWord) \n")
        press(button("الانضمام"), "«الانضمام» with a refused name")
        appears(refusal, "the form asks for another name")
        XCTAssertTrue(name.exists, "and stays")
    }

    func testPressingAnotherHouse() {
        open("circle-houses-plus")
        let other = button("بيت أهل أمي")
        press(other, "the other house, in the houses")
        // The demo opens the houses again whenever a house comes up: then the other one is marked in them.
        XCTAssertTrue(soon { other.exists ? other.value as? String == "البيت المعروض" : text("بيت أهل أمي").exists },
                      "the other house is the one shown")
    }

    // MARK: Plus

    func testPressingThePlans() {
        open("paywall")
        let free = text("لا يُخصم شيء اليوم")
        press(plusPage, "the button on Plus's first page")
        appears(free, "the second page opens, with the trial")
        let monthly = button(starting: "شهري")
        appears(monthly, "the monthly plan is not on the page")
        sleep(1)        // the page still coming in
        let stood = monthly.frame.midY
        press(monthly, "the monthly plan")
        appears(text("بلس كاملًا من اليوم"), "the page is about the monthly plan")
        XCTAssertEqual(monthly.frame.midY, stood, accuracy: 1, "and the plans stay under the finger")
        appears(button("الاشتراك الآن"), "its button too")
        press(button(starting: "سنوي"), "the yearly plan")
        appears(free, "the page is about the yearly plan's trial again")
        press(button("رجوع"), "the back button on Plus's second page")
        appears(plusPage, "the back button goes back to the first page")
        pullDown(plusTitle, plusPage, "Plus")
    }

    /// The links stand where the first page's button was: two quick taps on it opened the terms in Safari.
    func testPressingTwiceOnPlus() {
        open("paywall")
        pressTwice(plusPage, "the button on Plus's first page")
        appears(text("لا يُخصم شيء اليوم"), "the second page opens")
        sleep(1)
        XCTAssertEqual(app.state, .runningForeground, "and nothing else")
    }

    /// Pulled down once Plus is on, its sheet left the prices standing under it.
    func testPullingDownPlusForFree() {
        open("paywall-price")
        let trial = button("بدء التجربة المجانية"), done = button("تمّ")
        press(button("لا أستطيع الدفع الآن"), "«لا أستطيع الدفع الآن»")
        press(button("تفعيل بلس مجانًا"), "«تفعيل بلس مجانًا»")
        appears(done, "Plus is on")
        pullDown("تمّ التفعيل. نسأل الله أن ينفع به.", done, "the sheet that gave Plus")
        goes(trial, "the prices go with it")
    }

    func testPressingPlusForFree() {
        open("paywall-price")
        let trial = button("بدء التجربة المجانية")
        press(button("لا أستطيع الدفع الآن"), "«لا أستطيع الدفع الآن»")
        press(button("تفعيل بلس مجانًا"), "«تفعيل بلس مجانًا»")
        press(button("تمّ"), "«تمّ», once Plus is on")
        goes(trial, "«تمّ» closes both pages")
        press(button("الإعدادات"), "the gear on Home, after Plus")
        appears(button(starting: "الهدف"), "Home answers again after Plus")
    }

    // MARK: The lock (Plus's; the App Store's build doesn't have it yet, so without "+ship")

    /// From its page without Plus to the prices, Plus for free, and the lock's own switches in the same place.
    func testPressingFromTheLockToPlus() {
        app.launchArguments = ["-screenshot", "lock-free"]
        app.launch()
        let prayers = app.switches["قفل تلقائي عند كل صلاة"].firstMatch
        press(plusPage, "the button on the lock's page")
        press(button("لا أستطيع الدفع الآن"), "«لا أستطيع الدفع الآن», at the prices at once")
        press(button("تفعيل بلس مجانًا"), "«تفعيل بلس مجانًا»")
        press(button("تمّ"), "«تمّ»")
        appears(prayers, "the lock's switches stand where the way to Plus was")
        goes(plusPage, "and that has gone")
        flip("قفل تلقائي عند كل صلاة")
    }

    // MARK: The prayer pause (its back button: GestureTests)

    func testPressingThroughThePause() {
        open("home-t2000")
        press(button(starting: "وقفة"), "Home's big button")
        for (length, prayer) in [("١٥", "١٠"), ("٢٠", "١٥"), ("٣٠", "٢٥"), ("٤٥", "٤٠")] {
            press(button(starting: length), "a pause of \(length) minutes")
            appears(anything(saying: "صلاة، \(prayer)"), "a pause of \(length) minutes leaves \(prayer) for the prayer")
        }
        press(button("بدء الوقفة"), "«بدء الوقفة»")
        press(button("أنهيتُ صلاتي"), "«أنهيتُ صلاتي»")
        let back = button("العودة")
        press(back, "«العودة», once the prayer is ticked")
        goes(back, "«العودة» goes back to Home")
        becomes(button(starting: "العشاء "), "سُجّلت الصلاة", "the prayer is ticked on Home")
    }

    /// «أنهيتُ صلاتي» comes up near where «بدء الوقفة» was, and «العودة» in its place.
    func testPressingTwiceInThePause() {
        open("home-t2000")
        let finish = button("أنهيتُ صلاتي"), back = button("العودة")
        press(button(starting: "وقفة"), "Home's big button")
        pressTwice(button("بدء الوقفة"), "«بدء الوقفة»")
        appears(finish, "the pause begins")
        sleep(1)
        XCTAssertTrue(finish.exists && !back.exists, "and the second tap doesn't log the prayer")
        pressTwice(finish, "«أنهيتُ صلاتي»")
        appears(back, "the prayer is logged")
        sleep(1)
        XCTAssertTrue(back.exists, "and the second tap doesn't leave the page")
    }

    // MARK: Setup

    private enum Step {
        static let face = "أيّ صورة تشبهك؟", who = "لمن هذه الخطة؟", name = "بماذا نناديك؟", city = "ما مدينتك؟"
        static let plan = "كم صفحة بعد كل صلاة؟", reminders = "تذكير لطيف", plus = "لتكتمل ختمتك"
        /// The step says «سحبة جانبية بعد كل آية»; this is what VoiceOver hears, and what a test can find.
        static let trial = "تسجيل كل آية بعد قراءتها"
    }

    private func reaches(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
        appears(text(step), "setup comes to «\(step)»", file: file, line: line)
    }

    private func chooseJeddah(file: StaticString = #filePath, line: UInt = #line) {
        press(button(starting: "اختيار المدينة"), "«اختيار المدينة» in setup", file: file, line: line)
        press(button("جدة"), "Jeddah, in the cities", file: file, line: line)
    }

    /// Alone, passing over whatever can be passed over.
    func testPressingThroughSetupAlone() {
        open("onboarding-welcome")
        press(button("لنبدأ"), "«لنبدأ»")
        reaches(Step.face)
        press(button("تجاوُز"), "«تجاوُز» under the pictures")
        reaches(Step.who)
        press(button("لي"), "«لي»")
        reaches(Step.city)
        chooseJeddah()
        reaches(Step.plan)
        press(button("التالي"), "«التالي» under the plan")
        reaches(Step.trial)
        press(button("تجاوُز"), "«تجاوُز» under the trial")
        reaches(Step.reminders)
        press(button("لاحقًا"), "«لاحقًا» under the reminders")
        reaches(Step.plus)
        press(button("متابعة بالنسخة المجانية"), "«متابعة بالنسخة المجانية»")
        appears(button("الإعدادات"), "setup ends on Home")
    }

    /// With the family, answering every step. In a demo «تفعيل التذكير» never asks iOS for its permission.
    func testPressingThroughSetupWithTheFamily() {
        open("onboarding-welcome")
        press(button("لنبدأ"), "«لنبدأ»")
        reaches(Step.face)
        let girl = button("بنت")
        press(girl, "the girl's picture")
        isChosen(girl, "the picture pressed is the one chosen")
        press(button("التالي"), "«التالي» under the pictures")
        reaches(Step.who)
        press(button(starting: "لي ولأهلي"), "«لي ولأهلي»")
        reaches(Step.name)
        press(button("التالي"), "«التالي» under the name")
        reaches(Step.city)
        chooseJeddah()
        reaches(Step.plan)
        press(button("التالي"), "«التالي» under the plan")
        reaches(Step.trial)
        press(button("تجاوُز"), "«تجاوُز» under the trial")
        reaches(Step.reminders)
        press(button("تفعيل التذكير"), "«تفعيل التذكير»")
        reaches(Step.plus)
        press(button("متابعة بالنسخة المجانية"), "«متابعة بالنسخة المجانية»")
        appears(button("إعدادات البيت"), "setup with the family ends on the family tab")
    }

    func testPressingOnFromARefusedName() {
        open("onboarding-name")
        reaches(Step.name)
        let field = app.textFields.firstMatch
        press(field, "the name in setup")
        field.typeText(" \(refusedWord) ")
        press(button("التالي"), "«التالي» under a refused name")
        appears(refusal, "setup asks for another name")
        XCTAssertTrue(text(Step.name).exists, "and stays on its step")
        field.typeText("8")
        goes(refusal, "typing again takes the refusal away")
    }

    /// From the last step to the first.
    func testPressingSetupsBackButtons() {
        open("onboarding-plus")
        reaches(Step.plus)
        var here = Step.plus
        for before in [Step.reminders, Step.trial, Step.plan, Step.city, Step.name, Step.who, Step.face] {
            press(button("رجوع"), "the back button on «\(here)»")
            appears(text(before), "the back button on «\(here)» goes back to «\(before)»")
            // One goes and then the other comes: the next press must find this one's button.
            goes(text(here), "«\(here)» makes way for the step before it")
            here = before
        }
        press(button("رجوع"), "the back button on «\(here)»")
        appears(button("لنبدأ"), "the back button on «\(here)» goes back to the welcome")
    }

    func testPressingSetupsPages() {
        open("onboarding-plan")
        let khatmah = anything(saying: "ختمة كاملة في رمضان")
        appears(khatmah, "the plan starts at one khatmah")
        let row = anything("بعد الظهر"), stood = row.frame.maxY
        stepPages(after: "الظهر", more: {
            self.goes(khatmah, "with a page more, the day is no longer one khatmah's")
            XCTAssertEqual(row.frame.maxY, stood, accuracy: 1, "and the columns stand where they stood")
        })
        appears(khatmah, "with the page taken back, it is one khatmah again")
    }

    /// The way on from Plus stands where «لاحقًا» was: two quick taps passed the page over and ended setup.
    func testPressingTwiceInSetup() {
        open("onboarding-notify")
        reaches(Step.reminders)
        pressTwice(button("لاحقًا"), "«لاحقًا» under the reminders")
        reaches(Step.plus)
        sleep(1)
        XCTAssertTrue(text(Step.plus).exists, "the page about Plus stays")
    }

    func testPressingTheCodeInSetup() {
        open("onboarding-welcome")
        let join = button("الانضمام")
        press(button("عندي رمز دعوة من أهلي"), "«عندي رمز دعوة من أهلي»")
        appears(join, "the page for a code opens")
        pullDown("عندي رمز", join, "the page for a code")
        press(button("لنبدأ"), "«لنبدأ», after the page for a code")
        reaches(Step.face)
    }

    func testPressingPlusInSetup() {
        open("onboarding-plus")
        let trial = button("بدء التجربة المجانية")
        press(plusPage, "the button about Plus in setup")
        appears(trial, "the page goes on to the trial and the price")
        XCTAssertTrue(button("متابعة بالنسخة المجانية").exists, "and the way on that costs nothing stays")
        press(button("رجوع"), "the back button, over the prices")
        appears(plusPage, "back to what Plus brings, not to the step before")
        press(button("متابعة بالنسخة المجانية"), "«متابعة بالنسخة المجانية»")
        appears(button("إعدادات البيت"), "setup ends")
    }

    // MARK: The last ten nights, and after Ramadan

    func testPressingTheNightsDeeds() {
        open("home-lastten")
        let title = button("قيام الليل")
        press(button(starting: "ليلة ٢٣"), "tonight's line on Home")
        appears(title, "the last ten nights open")
        for deed in ["قيام الليل", "قراءة القرآن", "الدعاء", "الصدقة"] {
            let tile = button(deed)
            press(tile, "«\(deed)»")
            isChosen(tile, "a press on «\(deed)» marks it done")
            press(tile, "«\(deed)», done")
            XCTAssertTrue(soon { tile.exists && !tile.isSelected }, "a second press on «\(deed)» takes it back")
        }
        pullDown("ليلة ٢٣", title, "the last ten nights")
    }

    func testPressingTheEidMoon() {
        open("ramadan-last-evening")
        let unseen = button("حساب رمضان ٣٠ يومًا")
        press(unseen, "«حساب رمضان ٣٠ يومًا» on Home")
        hurry(button("تراجُع"), "«تراجُع» after the moon's answer")
        appears(unseen, "«تراجُع» asks about the moon again")
    }

    func testPressingShawwalsFasts() {
        open("shawwal-more")
        let two = anything(saying: "يومان من ٦")
        appears(two, "two fasts are kept")
        press(button("تسجيل يوم صيام"), "«تسجيل يوم صيام»")
        goes(two, "a fast more is kept")
        press(button("إلغاء آخر يوم صيام"), "the undo beside «تسجيل يوم صيام»")
        appears(two, "the undo takes the fast back")
    }

    func testPressingWhatIsLeftOfRamadan() {
        open("shawwal-behind")
        let left = button(starting: "بقيت")
        press(left, "what is left of Ramadan's khatmah, on Home")
        press(button(starting: "الإكمال حتى"), "the finish at the same pace")
        goes(left, "with a finish chosen, the line leaves Home")
    }
}
