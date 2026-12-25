import UIKit
import XCTest

/// The real app through its own screens, with its real files, against the real server: a family from the first screen
/// to the last, and a relative with a code. Everything else here uses made-up houses (`-screenshot`), and the core's
/// tests a stand-in for the server.
///
/// Only when asked for by name: `-f gestures=true -f machines='[0]' -f only=LiveHouseTests`, which also signs the build
/// (unsigned, an app has no Keychain, and the account is kept there). Each run makes four accounts and two houses named
/// «اختبار», and `tearDown` deletes them all, however the test ended; a line that begins with `LEFT` in `test.log` is
/// one that is still on the server. The `STEP` lines say how long everything took.
final class LiveHouseTests: XCTestCase {
    private var app: XCUIApplication!
    private var relative = Relative()
    /// The app may have an account on the server.
    private var appHasAccount = false
    private var began = Date()

    /// As in ButtonTests: a build machine's first launch is slow, and swallows the first touch.
    override class func setUp() {
        let app = XCUIApplication()
        app.launchArguments = ["-live", "fresh"]
        app.launch()
        // Not by looking for a button: on a Mac that has only just woken, each look counted as a failure.
        _ = app.wait(for: .runningForeground, timeout: 90)
        sleep(15)
        app.terminate()
    }

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        relative = Relative()
        appHasAccount = false
        began = Date()
    }

    /// Runs after a failure too. The app's own account is known only to the app, so the app is asked to delete it.
    override func tearDown() {
        continueAfterFailure = true
        let relative = self.relative
        do { try ask { try await relative.deleteAccount() } } catch {
            print("LEFT the relative's account: \(error)")
            XCTFail("the relative's account is still on the server: \(error)")
        }
        if appHasAccount {
            var gone = false
            for _ in 1...2 where !gone {
                app.terminate()
                open("forget")
                let yes = app.alerts["forgotten"].firstMatch, no = app.alerts["kept"].firstMatch
                _ = soon(within: 90) { yes.exists || no.exists }
                gone = yes.exists
            }
            if !gone {
                print("LEFT the app's account")
                XCTFail("the app's account is still on the server")
            }
        }
        step("cleaned up")
        app.terminate()
    }

    // MARK: The two tests

    private let me = "اختبار أ", them = "اختبار ب"

    func testAFamilyFromTheFirstScreenToTheLast() throws {
        let relative = self.relative, them = self.them, me = self.me, house = "بيت اختبار"
        open("fresh")
        setUpForAFamily()

        // 2. A house, and its code from the server.
        let name = app.textFields["اسم البيت"].firstMatch
        appears(name, "setup for a family ends in the form for its house", within: 40)
        step("the form for a house")
        press(name, "the house's name")
        name.typeText(house + "\n")
        guard let create = inFront(app.buttons, "إنشاء البيت") else { return XCTFail("«إنشاء البيت» in the form is out of sight") }
        appHasAccount = true
        press(create, "«إنشاء البيت» in the form")
        appears(text("البيت جاهز، وينتظر أهله"), "the server made the house", within: 60)
        step("the house is made")
        let code = codeFromTheInvitation()
        step("the code: \(code.count) letters")

        // 3. A relative joins from outside.
        XCTAssertTrue(try ask { try await relative.join(code, as: them) }, "the code in the invitation opens the house")
        let id = try XCTUnwrap(try ask { try await relative.houses().first?.id })
        step("the relative has joined")
        let face = button(them), first = button("قراءة الجزء ١")
        appears(face, "the relative comes into the app by itself", within: 100)
        step("the app shows the relative")
        appears(first, "the app's person has a part to read")
        press(button("التفاصيل"), "«التفاصيل» on the family tab")
        let chip = button("رمز الدعوة"), title = text("أهل البيت")
        appears(title, "the house's details open")
        bring(chip, "the code in the details")
        XCTAssertEqual(chip.value as? String, code, "the code in the details is the invitation's")
        pullDown("أهل البيت", chip, "the details")

        try ask { try await relative.report(id, pages: 3, of: 5) }
        XCTAssertTrue(soon(within: 100) { face.exists && (face.value as? String)?.contains("٣ من") == true }, "the relative's pages today reach the app")
        step("the app shows the relative's pages")

        // 4. Both read.
        press(first, "the family's big button")
        press(button("قراءة الجزء"), "«قراءة الجزء» on the part's sheet")
        appears(anything(saying: "الجزء ١ من الختمة المشتركة"), "the mushaf opens at the part", within: 40)
        for n in 1...7 { swipe(verse(n), "verse \(n) of al-Fatiha", to: n.isMultiple(of: 2) ? -130 : 130) }
        appears(anything(saying: "تمّت السورة"), "al-Fatiha is read")
        step("a page is read")
        try theRelativeSees("the page just read") { $0.members.contains { $0.name == me && $0.today_pages == 1 } }
        goTo("العائلة", place: 1)
        markOnPaper(1)
        appears(button("قراءة الجزء ٢"), "the first part counts, and the next one is offered")
        try theRelativeSees("the first part read") { $0.isDone(1) }
        step("a part is read, and the relative sees it")

        let theirs = try ask { try await relative.houses().first?.mine ?? [] }
        XCTAssertEqual(theirs, Array(16...30), "the second half is the relative's")
        for juz in theirs { XCTAssertTrue(try ask { try await relative.finish(juz, in: id, round: 0) }, "the relative's part \(juz) is accepted") }
        appears(text("قُرئ ١٦ من ٣٠ جزءًا"), "the relative's parts reach the app", within: 100)
        step("the app shows the relative's fifteen parts")
        for juz in 2...14 { markOnPaper(juz) }
        markOnPaper(15, last: true)
        step("the last part is read")
        let share = button("مشاركة الختمة"), finished = text("تمّت الختمة، الحمد لله.")
        appears(share, "the finished khatmah has the button that shares it", within: 60)
        appears(finished, "the family's khatmah is finished")
        try theRelativeSees("the khatmah finished") { $0.khatmahs_completed == 1 && !$0.isDone(1) }
        step("the khatmah is finished")

        // 5. Closed and opened again.
        app.terminate()
        open("again")
        appears(button("الإعدادات"), "the app opens on Home, not in setup", within: 60)
        appears(button(house), "with the family's card")
        goTo("العائلة", place: 1)
        appears(text(house), "the house is still there")
        appears(face, "with the relative")
        appears(share, "and the finished khatmah")
        appears(finished, "in its words")
        XCTAssertTrue(soon { (self.button("أنت").value as? String)?.contains("١ من") == true }, "and the page read today")
        step("opened again, everything is there")
        try ask { try await relative.leave(id) }
        goes(face, "the relative who left leaves the app", within: 100)
        step("the app shows that the relative has left")

        // 6. Everything deleted from the server.
        goTo("الرئيسية", place: 0)
        press(button("الإعدادات"), "the gear on Home")
        let delete = button(starting: "حذف بياناتي من الخادم")
        appears(button(starting: "الهدف"), "settings open")
        bring(delete, "the way to delete one's data")
        press(delete, "«حذف بياناتي من الخادم»")
        press(button("حذف"), "«حذف» in the question")
        appears(text("حُذفت البيانات من الخادم."), "the app says that the data is deleted", within: 60)
        XCTAssertFalse(try ask { try await relative.join(code, as: them) }, "the house is gone from the server")
        appHasAccount = false
        press(button("تمام"), "«تمام»")
        // And it doesn't come back.
        app.terminate()
        open("again")
        goTo("العائلة", place: 1)
        appears(button("إنشاء البيت"), "the family tab is empty again")
        step("deleted")
    }

    func testJoiningWithACode() throws {
        let relative = self.relative, them = self.them, me = self.me, house = "اختبار الرمز"
        let made = try ask { try await relative.create(house, as: them) }
        let code = made.code, shown = "\(code.prefix(4)) \(code.suffix(4))"
        step("the relative has a house")

        open("fresh")
        press(button("عندي رمز دعوة من أهلي"), "«عندي رمز دعوة من أهلي»")
        let field = app.textFields["رمز الدعوة"].firstMatch, join = button("الانضمام")
        typeCode(code == "ZZZZ2222" ? "ZZZZ3333" : "ZZZZ2222", in: field, "a wrong code")
        let name = app.textFields["اسمك كما يراه أهلك"].firstMatch
        press(name, "your name in the form for a code")
        name.typeText(me + "\n")
        appHasAccount = true
        press(join, "«الانضمام» with a wrong code")
        let none = anything(saying: "لم نجد بيتًا بهذا الرمز")
        appears(none, "a wrong code says so", within: 60)
        step("a wrong code says so")

        // The whole message, as it comes in WhatsApp (`Copy.Circle.inviteMessage`).
        empty(field)
        UIPasteboard.general.string = "دعوة للانضمام إلى بيتنا في «ختمة البيت»، لنختم القرآن معًا 🤍 الرمز: \(code) — khatmatalbait://join/\(code)"
        paste(into: field, "the code")
        becomes(field, shown, "the form finds the code in the message, and shows it")
        goes(none, "what was said of the wrong code goes with it")
        field.typeText("\n")        // the keyboard lies over the button
        press(join, "«الانضمام» with the invitation")
        reaches(Step.city, within: 60)
        try theRelativeSees("the app's person in the house") { $0.members.contains { $0.name == me } }
        step("joined with the invitation")
        chooseJeddah()
        reaches(Step.plan)
        press(button("التالي"), "«التالي» under the plan")
        reaches(Step.reminders)
        press(button("لاحقًا"), "«لاحقًا» under the reminders")
        reaches(Step.plus)
        press(button("متابعة بالنسخة المجانية"), "«متابعة بالنسخة المجانية»")
        let face = button(them)
        appears(text(house), "setup ends in the house joined", within: 40)
        appears(face, "with the relative who made it")
        appears(button("قراءة الجزء ١٦"), "and a part to read")
        step("setup ends in the house")

        // Out of it, and back in with the code typed.
        press(button("إعدادات البيت"), "the gear on the family tab")
        let leave = button(starting: "مغادرة البيت")
        bring(leave, "the way out of the house")
        XCTAssertTrue(standsStill(leave), "the way out of the house stands still")
        let row = leave.frame
        press(leave, "«مغادرة البيت»")
        appears(text("مغادرة البيت؟"), "leaving asks first")
        answer("مغادرة البيت", over: row)
        let empties = button("إنشاء البيت")
        appears(empties, "the house has gone from the app", within: 40)
        try theRelativeSees("that the app's person has left") { $0.members.count == 1 }
        step("left the house")
        press(button("عندي رمز"), "«عندي رمز» on the empty family tab")
        typeCode(code, in: field, "the right code")
        becomes(field, shown, "the code typed stands in the form")
        press(join, "«الانضمام» with the code typed")
        appears(text(house), "the code typed opens the house", within: 60)
        appears(face, "with the relative")
        try theRelativeSees("the app's person back in the house") { $0.members.contains { $0.name == me } }
        step("joined with the code typed")
    }

    // MARK: Setup

    private enum Step {
        static let face = "أيّ صورة تشبهك؟", who = "لمن هذه الخطة؟", name = "بماذا نناديك؟", city = "ما مدينتك؟"
        static let plan = "كم صفحة بعد كل صلاة؟", reminders = "تذكير لطيف", plus = "لتكتمل ختمتك"
        /// What VoiceOver hears of «سحبة جانبية بعد كل آية».
        static let trial = "تسجيل كل آية بعد قراءتها"
    }

    private func reaches(_ step: String, within s: TimeInterval = 30, file: StaticString = #filePath, line: UInt = #line) {
        appears(text(step), "setup comes to «\(step)»", within: s, file: file, line: line)
        self.step("setup: \(step)")
    }

    private func chooseJeddah() {
        press(button(starting: "اختيار المدينة"), "«اختيار المدينة» in setup")
        press(button("جدة"), "Jeddah, in the cities")
    }

    private func setUpForAFamily() {
        press(button("لنبدأ"), "«لنبدأ»")
        reaches(Step.face)
        press(button("ولد"), "the boy's picture")
        press(button("التالي"), "«التالي» under the pictures")
        reaches(Step.who)
        press(button(starting: "لي ولأهلي"), "«لي ولأهلي»")
        reaches(Step.name)
        let name = app.textFields.firstMatch
        press(name, "the name in setup")
        name.typeText(me)
        press(button("التالي"), "«التالي» under the name")
        reaches(Step.city)
        chooseJeddah()
        reaches(Step.plan)
        // The + at the left end of its row: VoiceOver has the row as one thing (`ButtonTests.stepPages`).
        let noon = anything("بعد الظهر")
        XCTAssertTrue(standsStill(noon), "the pages after Dhuhr are on the screen")
        let before = noon.value as? String
        noon.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(CGVector(dx: 22, dy: 0)).tap()
        XCTAssertTrue(soon { noon.exists && noon.value as? String != before }, "the + after Dhuhr adds a page")
        press(button("التالي"), "«التالي» under the plan")
        reaches(Step.trial)
        for n in 1...3 { swipe(verse(n), "verse \(n) of the trial", to: 130) }
        appears(anything(saying: "تمّت سورة العصر"), "the trial's three verses are read")
        press(button("التالي"), "«التالي» under the trial")
        reaches(Step.reminders)
        press(button("تفعيل التذكير"), "«تفعيل التذكير»")
        // iOS's own question.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons
            .matching(called("Allow", "السماح")).firstMatch
        XCTAssertTrue(soon(within: 40) { allow.exists }, "iOS asks about the reminders")
        step("iOS asks about the reminders")
        allow.tap()
        reaches(Step.plus)
        // Without the App Store's prices the button says «خيارات بلس», with them how many days are free.
        press(app.buttons.matching(NSPredicate(format: "label == %@ OR label CONTAINS %@", "خيارات بلس", "أيام مجانًا")).firstMatch,
              "the button on Plus's first page")
        press(button("لا أستطيع الدفع الآن"), "«لا أستطيع الدفع الآن»")
        press(button("تفعيل بلس مجانًا"), "«تفعيل بلس مجانًا»")
        press(button("تمّ"), "«تمّ», once Plus is on")
    }

    // MARK: The house

    /// A house of one shows its code nowhere: it goes out in the invitation. So the invitation is copied in iOS's share
    /// sheet and pasted where a relative would paste it, and the form says which code it found.
    private func codeFromTheInvitation() -> String {
        press(button("دعوة الأهل والأصحاب"), "the invitation, the big button of a house of one")
        let copy = app.descendants(matching: .any).matching(called("Copy", "نسخ")).firstMatch
        appears(copy, "iOS's share sheet offers to copy the invitation", within: 90)
        step("the share sheet is open")
        press(copy, "«Copy» in the share sheet")
        goes(copy, "copying closes the share sheet", within: 40)
        press(button("إعدادات البيت"), "the gear on the family tab")
        press(button("عندي رمز"), "«عندي رمز» in the house's settings")
        let field = app.textFields["رمز الدعوة"].firstMatch, join = button("الانضمام")
        paste(into: field, "the code")
        XCTAssertTrue(soon { (field.value as? String)?.filter { $0 != " " }.count == 8 }, "the form finds the code in the app's own invitation")
        let code = (field.value as? String ?? "").filter { $0 != " " }
        pullDown("عندي رمز", join, "the page for a code")
        return code
    }

    /// The family's big button for the next part, and «قرأتُه من المصحف الورقي».
    private func markOnPaper(_ juz: Int, last: Bool = false) {
        let paper = button("قرأتُه من المصحف الورقي")
        press(button("قراءة الجزء \(arabic(juz))"), "the family's big button, for part \(juz)")
        press(paper, "«قرأتُه من المصحف الورقي» for part \(juz)")
        if last { press(button("تأكيد إتمام الختمة"), "«تأكيد إتمام الختمة» for the last part") }
        goes(paper, "the sheet of part \(juz) closes")
    }

    private func theRelativeSees(_ what: String, _ it: (Relative.House) -> Bool, file: StaticString = #filePath, line: UInt = #line) throws {
        let relative = self.relative, until = Date().addingTimeInterval(75)
        while true {
            if let house = try? ask({ try await relative.houses().first }), it(house) { return }
            guard Date() < until else { return XCTFail("the relative never sees \(what)", file: file, line: line) }
            sleep(4)
        }
    }

    // MARK: The code's field

    /// In one go, as quick as fingers get: no letter may be lost while the field makes two groups of them.
    private func typeCode(_ code: String, in field: XCUIElement, _ name: String) {
        press(field, "the field for a code")
        field.typeText(code)
        XCTAssertTrue(soon { (field.value as? String)?.filter { $0 != " " } == code }, "\(name) stands in the field as typed, not as «\(field.value ?? "")»")
        field.typeText("\n")
    }

    private func empty(_ field: XCUIElement) {
        // After its last letter.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 9))
        XCTAssertTrue(soon { (field.value as? String)?.contains("Z") != true }, "the code can be deleted")
    }

    /// iOS's own «Paste», the way that asks for no permission.
    private func paste(into field: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let item = app.descendants(matching: .any).matching(called("Paste", "لصق")).firstMatch
        press(field, "the field for \(name)", file: file, line: line)
        for _ in 1...4 {
            if soon(within: 5, { item.exists }) {
                item.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                return goes(item, "the paste menu closes", file: file, line: line)
            }
            field.press(forDuration: 1.2)
        }
        print("ON THE SCREEN\n" + app.debugDescription)
        XCTFail("iOS offers nothing to paste into the field for \(name)", file: file, line: line)
    }

    // MARK: Finding, pressing and looking, as in ButtonTests

    private func open(_ mode: String) {
        app.launchArguments = ["-live", mode]
        app.launch()
        step("launched: \(mode)")
    }

    private func step(_ what: String) { print("STEP \(Int(Date().timeIntervalSince(began))) s: \(what)") }

    private func arabic(_ n: Int) -> String {
        let digits = Array("٠١٢٣٤٥٦٧٨٩")
        return String(String(n).compactMap { $0.wholeNumberValue.map { digits[$0] } })
    }

    private func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    private func button(starting words: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
    }

    /// What iOS itself says, in the phone's language or in the app's.
    private func called(_ english: String, _ arabic: String) -> NSPredicate {
        NSPredicate(format: "label == %@ OR label == %@", english, arabic)
    }

    private func text(_ label: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func anything(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func anything(saying words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    private func verse(_ n: Int) -> XCUIElement { button(starting: "الآية \(arabic(n))،") }

    /// What lies under a sheet is still there to be found, sometimes by the same words: the one in front.
    private func inFront(_ kind: XCUIElementQuery, _ label: String) -> XCUIElement? {
        var found: XCUIElement?
        _ = soon {
            found = kind.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex.first { $0.isHittable }
            return found != nil
        }
        return found
    }

    /// The answer in iOS's own question, when the row that asked it has the same words.
    private func answer(_ label: String, over row: CGRect, file: StaticString = #filePath, line: UInt = #line) {
        var found: XCUIElement?
        _ = soon {
            found = self.app.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex
                .last { abs($0.frame.midY - row.midY) > 4 || abs($0.frame.midX - row.midX) > 4 }
            return found != nil
        }
        guard let found else {
            print("ON THE SCREEN\n" + app.debugDescription)
            return XCTFail("iOS's question has no «\(label)»", file: file, line: line)
        }
        press(found, "«\(label)» in the question", file: file, line: line)
    }

    /// Three looks at least: on a slow build machine one has taken 45 seconds.
    private func soon(within s: TimeInterval = 20, _ answer: () -> Bool) -> Bool {
        let until = Date().addingTimeInterval(s)
        var looks = 1
        while !answer() {
            if Date() > until, looks >= 3 { return false }
            looks += 1
            usleep(200_000)
        }
        return true
    }

    /// A touch where the control stands, once it is there, on the screen and standing still (`ButtonTests.press`).
    private func press(_ control: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        guard standsStill(control) else {
            print("ON THE SCREEN\n" + app.debugDescription)
            return XCTFail("\(name) is not on the screen, or never stands still", file: file, line: line)
        }
        print("PRESS \(name)")
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func standsStill(_ control: XCUIElement) -> Bool {
        var last = CGRect.null
        return soon(within: 40) {
            guard control.exists else { return false }
            let now = control.frame, still = abs(now.midX - last.midX) < 1 && abs(now.midY - last.midY) < 1
            last = now
            return still && !now.isEmpty && app.frame.contains(CGPoint(x: now.midX, y: now.midY))
        }
    }

    /// A verse sent off the screen by a finger.
    private func swipe(_ card: XCUIElement, _ name: String, to dx: CGFloat, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(standsStill(card), "\(name) is not on the screen", file: file, line: line)
        let from = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.02, thenDragTo: from.withOffset(CGVector(dx: dx, dy: 0)), withVelocity: 400, thenHoldForDuration: 0.1)
        goes(card, "\(name), swiped, is read", file: file, line: line)
    }

    private func appears(_ thing: XCUIElement, _ said: String, within s: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) {
        if soon(within: s, { thing.exists }) { return }
        print("ON THE SCREEN\n" + app.debugDescription)
        XCTFail(said, file: file, line: line)
    }

    private func goes(_ thing: XCUIElement, _ said: String, within s: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) {
        if soon(within: s, { !thing.exists }) { return }
        print("ON THE SCREEN\n" + app.debugDescription)
        XCTFail(said, file: file, line: line)
    }

    private func becomes(_ thing: XCUIElement, _ value: String, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(soon { thing.exists && thing.value as? String == value }, "\(said), not «\(thing.value ?? "")»", file: file, line: line)
    }

    private func pullDown(_ title: String, _ inside: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let title = inFront(app.staticTexts, title) else {
            return XCTFail("\(name) has no title in sight to pull it down by", file: file, line: line)
        }
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)),
                   withVelocity: .fast, thenHoldForDuration: 0)
        goes(inside, "\(name) closes when it is pulled down", file: file, line: line)
    }

    private func bring(_ thing: XCUIElement, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        _ = soon(within: 3) { thing.exists }
        for _ in 0..<12 {
            if thing.exists, thing.frame.maxY <= app.frame.height * 0.92, thing.frame.minY >= app.frame.height * 0.06 { return }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.36)),
                       withVelocity: .default, thenHoldForDuration: 0.2)
        }
        XCTFail("\(name) can't be scrolled into sight", file: file, line: line)
    }

    private func goTo(_ tab: String, place: Int, file: StaticString = #filePath, line: UInt = #line) {
        appears(app.tabBars.firstMatch, "the tab bar is not on the screen", file: file, line: line)
        let named = app.tabBars.buttons[tab].firstMatch
        press(named.exists ? named : app.tabBars.buttons.element(boundBy: place), "the tab «\(tab)»", file: file, line: line)
    }

    // MARK: Asking the server from here

    private final class Answer<T>: @unchecked Sendable { var result: Result<T, Error>? }

    /// The test itself stays off `async`: there a failure doesn't stop it.
    @discardableResult
    private func ask<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) throws -> T {
        let answer = Answer<T>(), came = XCTestExpectation(description: "the server answers")
        Task.detached {
            do { answer.result = .success(try await work()) } catch { answer.result = .failure(error) }
            came.fulfill()
        }
        guard XCTWaiter().wait(for: [came], timeout: 120) == .completed, let result = answer.result else { throw Relative.Refused("no answer in two minutes") }
        return try result.get()
    }
}

/// A relative on another phone: the endpoints of `SupabaseCircles`, asked by hand, so that the app's own client isn't
/// what it is tested with.
private actor Relative {
    struct Refused: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    struct House: Decodable, Sendable {
        struct Member: Decodable, Sendable { let id, name: String; let today_pages: Int }
        let id, name, code, my_member_id: String
        let khatmahs_completed: Int
        let members: [Member]
        /// The thirty parts in order: the holder's place in `members`, «-» for no one, «+» once read ("0+ 0 - 1").
        let parts: String

        private var slots: [Substring] { parts.split(separator: " ") }
        func isDone(_ juz: Int) -> Bool { slots[juz - 1].hasSuffix("+") }
        /// This relative's parts still to be read.
        var mine: [Int] {
            let place = members.firstIndex { $0.id == my_member_id }.map(String.init)
            return slots.indices.filter { String(slots[$0]) == place }.map { $0 + 1 }
        }
    }

    private struct Account: Decodable {
        struct User: Decodable { let id: String }
        let access_token: String
        let user: User
    }

    // The app's own (`Config`), public by design: what they may do is decided by the server.
    private let server = URL(string: "https://tkgtyrobvittcgdgfrce.supabase.co")!
    private let key = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRrZ3R5cm9idml0dGNnZGdmcmNlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1NjYyMjcsImV4cCI6MjExMjE0MjIyN30.gWhfpjrMoy9a645WKmkN14FvZHLdllxquZYY3T8_y9I"
    private let session = URLSession(configuration: .ephemeral)
    private var account: Account?

    private func signedIn() async throws -> Account {
        if let account { return account }
        let made = try JSONDecoder().decode(Account.self, from: try await send("auth/v1/signup", ["data": [String: String]()], token: key))
        account = made
        return made
    }

    func create(_ house: String, as name: String) async throws -> House {
        _ = try await call("create_circle", ["circle_name": house, "member_name": name, "max_members": 10, "request_id": UUID().uuidString])
        guard let made = try await houses().first else { throw Refused("the house just made isn't there") }
        return made
    }

    /// False: no house has this code.
    func join(_ code: String, as name: String) async throws -> Bool {
        String(decoding: try await call("join_circle", ["invite_code": code, "member_name": name]), as: UTF8.self) != "null"
    }

    func houses() async throws -> [House] {
        struct Since: Decodable { let houses: [House]? }
        let data = try await call("my_circles_since", ["viewer_day": Self.day, "known": NSNull()])
        return try JSONDecoder().decode(Since.self, from: data).houses ?? []
    }

    func finish(_ juz: Int, in house: String, round: Int) async throws -> Bool {
        String(decoding: try await call("set_juz_done", ["c": house, "j": juz, "d": true, "expected_khatmah": round]), as: UTF8.self) == "true"
    }

    /// Today's pages, with the hour this relative's day ends, so that they show whatever day it is on the app's phone.
    func report(_ house: String, pages: Int, of target: Int) async throws {
        let me = try await signedIn()
        let ends = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 3600).rounded(.down) * 3600 + 4 * 3600)
        _ = try await send("rest/v1/circle_members?user_id=eq.\(me.user.id)&circle_id=eq.\(house)",
                           ["day": Self.day, "today_pages": pages, "today_target": target, "day_ends": ISO8601DateFormatter().string(from: ends)],
                           token: me.access_token, method: "PATCH")
    }

    func leave(_ house: String) async throws { _ = try await call("leave_circle", ["c": house]) }

    /// Nothing to do without an account.
    func deleteAccount() async throws {
        guard account != nil else { return }
        _ = try await call("delete_my_account", [:])
        account = nil
    }

    private static var day: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Riyadh")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func call(_ function: String, _ body: [String: Any]) async throws -> Data {
        try await send("rest/v1/rpc/\(function)", body, token: try await signedIn().access_token)
    }

    private func send(_ path: String, _ body: [String: Any], token: String, method: String = "POST") async throws -> Data {
        var request = URLRequest(url: URL(string: "\(server.absoluteString)/\(path)")!)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw Refused("\(path.prefix { $0 != "?" }) answered \(status): \(String(decoding: data, as: UTF8.self))") }
        return data
    }
}
