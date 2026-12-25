import XCTest

/// A finger on the real app: screenshots can't show a gesture that jumps, sticks or needs too much force. CI films
/// these while they run.
final class GestureTests: XCTestCase {
    private var app: XCUIApplication!

    /// The first launch on a build machine took 36 seconds and swallowed the first touch: one launch before the tests,
    /// so what they measure is the app.
    override class func setUp() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshot", "reader"]
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 60)
        sleep(4)
        app.terminate()
    }

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    private func open(_ screen: String) {
        app.launchArguments = ["-screenshot", screen]
        app.launch()
        sleep(3)
    }

    private func verse(_ n: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "الآية \(n)،")).firstMatch
    }

    private func anything(saying words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    /// From a point of the card, across the screen by `dx` points.
    private func drag(_ card: XCUIElement, dx: CGFloat, dy: CGFloat = 0, velocity: XCUIGestureVelocity = 400, hold: TimeInterval = 0) {
        let from = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.02, thenDragTo: from.withOffset(CGVector(dx: dx, dy: dy)), withVelocity: velocity,
                   thenHoldForDuration: hold)
    }

    /// Asked again and again for a quarter of a minute: on a slow build machine one look takes a second or more, and
    /// four seconds ran out on a verse the film shows already marked.
    private func gone(_ card: XCUIElement) -> Bool {
        let until = Date().addingTimeInterval(15)
        while card.exists {
            if Date() > until { return false }
            usleep(300_000)
        }
        return true
    }

    // MARK: The mushaf, verse by verse

    func testAShortSlowPullChangesNothing() {
        open("reader")
        let card = verse("٧٣")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        let before = card.frame
        drag(card, dx: 40, velocity: 60, hold: 0.6)
        sleep(1)
        XCTAssertTrue(card.exists)
        // By its middle: iOS gives now the card's frame, now its whole row's.
        XCTAssertEqual(card.frame.midX, before.midX, accuracy: 1, "back in its place")
    }

    /// The app too busy to follow the finger, each whole swipe reaches it in one go: they count all the same, the next as
    /// well as the first, and the page still scrolls.
    func testSwipesCountOnABusyPhone() {
        open("reader-busy")
        for (n, dx) in [("٧٣", CGFloat(120)), ("٧٤", CGFloat(-120)), ("٧٥", CGFloat(120))] {
            let card = verse(n)
            XCTAssertTrue(card.waitForExistence(timeout: 20))
            drag(card, dx: dx, velocity: 600, hold: 0)
            XCTAssertTrue(gone(card), "verse \(n) pulled \(dx)")
        }
    }

    func testAQuarterOfTheCardMarksIt() {
        open("reader")
        for (n, dx) in [("٧٣", CGFloat(110)), ("٧٤", CGFloat(-110)), ("٧٥", CGFloat(110)), ("٧٦", CGFloat(-110))] {
            let card = verse(n)
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            drag(card, dx: dx, velocity: 220, hold: 0.4)
            XCTAssertTrue(gone(card), "verse \(n) pulled \(dx)")
        }
        XCTAssertTrue(app.tabBars.firstMatch.exists, "the tab bar stays")
    }

    func testALightFlickMarksIt() {
        open("reader")
        let card = verse("٧٣")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        drag(card, dx: 60, velocity: 1400)
        XCTAssertTrue(gone(card))
    }

    func testBackAndForthOnOneCardThenLetGo() {
        open("reader")
        let card = verse("٧٣")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        let before = card.frame
        for dx in [CGFloat(50), -50, 45, -45, 50, -40] { drag(card, dx: dx, velocity: 150, hold: 0.1) }
        sleep(1)
        XCTAssertTrue(card.exists)
        XCTAssertEqual(card.frame.minX, before.minX, accuracy: 1)
        XCTAssertEqual(card.frame.minY, before.minY, accuracy: 1, "nothing moved up or down")
    }

    func testUpAndDownScrollsThePage() {
        open("reader")
        let card = verse("٧٥")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        let before = card.frame.minY
        drag(card, dx: 6, dy: -220, velocity: 700, hold: 0.2)
        sleep(1)
        XCTAssertLessThan(card.exists ? card.frame.minY : -1, before - 80)
    }

    // MARK: The words alone

    /// The card's own button; the tab bar goes and comes with it.
    private var index: XCUIElement { app.buttons["الفهرس"].firstMatch }
    private func bars(_ shown: Bool, _ said: String, file: StaticString = #filePath, line: UInt = #line) {
        let until = Date().addingTimeInterval(8)
        while index.exists != shown || app.tabBars.firstMatch.exists != shown {
            if Date() > until { return XCTFail(said + " (card \(index.exists), tab bar \(app.tabBars.firstMatch.exists))", file: file, line: line) }
            usleep(200_000)
        }
    }
    /// Not `slowly`, the page glides on after it: 270 pt after a drag of 60.
    private func scroll(_ dy: CGFloat, slowly: Bool = false) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: dy)), withVelocity: slowly ? 80 : 500, thenHoldForDuration: slowly ? 0.6 : 0.2)
        sleep(1)
    }
    private func tapThePage() { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap() }

    /// Reading on sends the card and the tab bar away, scrolling back a little brings them back; the same in both layouts.
    func testReadingOnLeavesTheWordsAlone() {
        // Verse by verse there is only as much to scroll as the verse is long: al-Baqara 282.
        for screen in ["reader-long-next", "reader-pages"] {
            open(screen)
            bars(true, "\(screen) opens with them")
            scroll(-60, slowly: true)
            bars(true, "\(screen): their place would stand empty, so they stay")
            scroll(-230)
            bars(false, "\(screen): reading on, they go")
            scroll(-120)
            bars(false, "\(screen): and stay away")
            scroll(130)
            bars(true, "\(screen): scrolling back, they return")
        }
    }

    /// A tap does either, and in the middle of a page not a line moves. (At its top they make way: the test below.)
    func testTappingThePageLeavesTheWordsAlone() {
        for screen in ["reader-long-next", "reader-pages-mid"] {
            open(screen)
            bars(true, "\(screen) opens with them")
            if screen == "reader-long-next" {
                // Partway down a verse taller than the screen, with the bars called back.
                scroll(-300)
                bars(false, "\(screen): reading on, they go")
                scroll(-300)
                // Well past the 56 pt that call them back (`ReadingMotion`, whose own tests hold it to that), and from
                // far enough down that they can't end at the top: a slow Mac moves the page by 52 of a drag of 100, or
                // stands still for nine seconds and hands over the whole of it as one flick, which glides, or as one
                // step with the finger already up.
                scroll(170, slowly: true)
                bars(true, "\(screen): scrolling back, they return")
                XCTAssertLessThan(verse("٢٨٢").frame.minY, 60, "still well down the verse")
            }
            let word = screen == "reader-long-next" ? verse("٢٨٢")
                : app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "قرأتُ صفحة")).firstMatch
            XCTAssertTrue(word.waitForExistence(timeout: 10))
            let before = word.frame.minY
            tapThePage()
            bars(false, "\(screen): a tap sends them away")
            XCTAssertEqual(word.frame.minY, before, accuracy: 1.5, "\(screen): the words stay where they were")
            tapThePage()
            bars(true, "\(screen): another brings them back")
            XCTAssertEqual(word.frame.minY, before, accuracy: 1.5, "\(screen): and the words still haven't moved")
        }
    }

    /// At the top of a page there are no words behind the card: gone, it left a black gap. So the words go up into its
    /// place, and come down again with it.
    func testTheTopOfAPageFillsTheCardsPlace() {
        for screen in ["reader", "reader-pages"] {
            open(screen)
            bars(true, "\(screen) opens with them")
            let word = verse(screen == "reader" ? "٧٣" : "٧٠")
            XCTAssertTrue(word.waitForExistence(timeout: 10))
            let before = word.frame.minY
            tapThePage()
            bars(false, "\(screen): a tap sends them away")
            sleep(1)
            XCTAssertLessThan(word.frame.minY, before - 90, "\(screen): and the words go up into the card's place")
            tapThePage()
            bars(true, "\(screen): another brings them back")
            sleep(1)
            XCTAssertEqual(word.frame.minY, before, accuracy: 1.5, "\(screen): and the words make way for the card")
        }
        // Nothing here to fill it with.
        open("reader-suradone")
        tapThePage()
        sleep(1)
        bars(true, "a tap leaves them where a sura is done")
    }

    /// Marking a verse isn't scrolling: whatever was there stays, away or not. And the next verse stands where the last
    /// one stood.
    func testMarkingAVerseMovesNoBar() {
        open("reader")
        bars(true, "the mushaf opens with them")
        drag(verse("٧٣"), dx: 120, velocity: 300, hold: 0.2)
        XCTAssertTrue(gone(verse("٧٣")))
        bars(true, "a verse marked, they stay")
        tapThePage()
        bars(false, "a tap sends them away")
        sleep(1)
        let place = verse("٧٤").frame.minY
        drag(verse("٧٤"), dx: 120, velocity: 300, hold: 0.2)
        XCTAssertTrue(gone(verse("٧٤")))
        bars(false, "a verse marked, they stay away")
        sleep(1)
        XCTAssertEqual(verse("٧٥").frame.minY, place, accuracy: 1.5, "the next verse in the last one's place")
    }

    /// After a verse taller than the screen, read down to its end, the next one begins at the top.
    func testTheVerseAfterALongOneBeginsAtTheTop() {
        open("reader-long-next")
        let long = verse("٢٨٢")
        XCTAssertTrue(long.waitForExistence(timeout: 15))
        for _ in 0..<2 { scroll(-420) }
        bars(false, "reading on, they go")
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        from.press(forDuration: 0.02, thenDragTo: from.withOffset(CGVector(dx: 130, dy: 0)), withVelocity: 300, thenHoldForDuration: 0.2)
        XCTAssertTrue(gone(long), "the long verse is read")
        sleep(1)
        bars(false, "and they stay away")
        let next = verse("٢٨٣")
        XCTAssertTrue(next.exists)
        XCTAssertGreaterThan(next.frame.minY, 40, "its beginning is in sight")
        XCTAssertLessThan(next.frame.minY, app.frame.height * 0.3, "at the top")
    }

    func testTakingBackTheLastVerse() {
        open("reader")
        let card = verse("٧٣")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        drag(card, dx: 120, velocity: 300, hold: 0.2)
        XCTAssertTrue(gone(card))
        let place = verse("٧٤").frame.minY
        app.buttons["إلغاء تسجيل الآية ٧٣"].firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 4))
        sleep(1)
        XCTAssertEqual(card.value as? String, "الآية الحالية", "it is the verse being read again")
        XCTAssertLessThan(card.frame.minY, place, "at the top, where the slot was")
    }

    /// A verse still waiting can't be read, so a swipe on it marks nothing, and a tap is the page's own.
    func testALaterVerseWaitsForItsTurn() {
        open("reader")
        let later = verse("٧٤")
        XCTAssertTrue(later.waitForExistence(timeout: 10))
        drag(later, dx: 120, velocity: 300, hold: 0.2)
        sleep(1)
        XCTAssertTrue(later.exists, "a swipe leaves it")
        XCTAssertEqual(verse("٧٣").value as? String, "الآية الحالية", "and the reading where it was")
        later.tap()
        bars(false, "a tap sends the bars away, as anywhere on the page")
        XCTAssertEqual(verse("٧٣").value as? String, "الآية الحالية", "and passes over nothing")
    }

    /// However hard it is pulled, the house stays in sight, and at the page's foot its last card. (The film shows how far
    /// it goes, and app.log says it: "PULL past the foot, at most 130".)
    func testHomeIsPulledOnlySoFar() {
        open("home")
        let start = app.buttons["الإعدادات"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        let before = start.frame.minY
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)), withVelocity: 700, thenHoldForDuration: 1)
        sleep(2)
        XCTAssertEqual(start.frame.minY, before, accuracy: 1.5, "let go, it is back in its place")

        let last = app.staticTexts["ختمتك"].firstMatch
        for _ in 0..<3 { app.swipeUp() }
        sleep(2)
        let foot = last.frame.minY
        XCTAssertLessThan(foot, app.frame.height * 0.8, "the last card is in sight")
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
        low.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)), withVelocity: 700, thenHoldForDuration: 1)
        sleep(2)
        XCTAssertEqual(last.frame.minY, foot, accuracy: 1.5, "let go at the foot, it is back in its place")
    }

    /// With everything alive, as on a person's phone, the ground breathes and stays under its painting. (It slid to and fro
    /// beside it, with a hard edge down the page, and every still picture was right.) Looked at on the bare floor between
    /// the majlis and the words, where nothing else is.
    func testTheGroundStaysUnderItsPainting() {
        open("circle-empty-t2130-alive")
        let create = app.buttons["إنشاء البيت"].firstMatch
        XCTAssertTrue(create.waitForExistence(timeout: 60))
        looks("opened there")
        // As people come to it: from another tab, and back to the app. Opened straight on it, the page never slid, not
        // even in the copy that did on a phone.
        for time in 1...2 {
            goTo("الرئيسية") { _ in 0 }
            sleep(2)
            goTo("العائلة") { $0 - 2 }
            XCTAssertTrue(create.waitForExistence(timeout: 30))
            looks("from Home, \(time)")
        }
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        XCTAssertTrue(create.waitForExistence(timeout: 30))
        looks("back in the app")
    }

    /// The tabs' names are drawn in their pictures; should iOS not say one, its place among them will do.
    private func goTo(_ tab: String, place: (Int) -> Int) {
        let tabs = app.tabBars.firstMatch.buttons, named = tabs[tab].firstMatch
        (named.exists ? named : tabs.element(boundBy: place(tabs.count))).tap()
    }

    /// Three looks at the floor under the majlis, over most of one breath of its light.
    private func looks(_ when: String) {
        for look in 1...3 {
            usleep(1_300_000)
            let edge = hardestEdge(from: 352, to: 376)
            print("EDGE \(when), look \(look): \(edge.step) at \(edge.x)")
            XCTAssertLessThan(edge.step, 15, "\(when), look \(look): an edge down the floor, \(edge.x) points from the left")
        }
    }

    /// The largest change of colour from one place to three points beside it, across the screen between two heights (red,
    /// green and blue together, 0 to 765).
    private func hardestEdge(from top: CGFloat, to bottom: CGFloat) -> (step: Double, x: Int) {
        guard let image = XCUIScreen.main.screenshot().image.cgImage else { return (765, 0) }
        let w = image.width, h = image.height, k = CGFloat(w) / app.frame.width
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let rows = Int(top * k)..<Int(bottom * k)
        let columns = (0..<w).map { x in
            rows.reduce(0.0) { sum, y in
                let i = (y * w + x) * 4
                return sum + Double(pixels[i]) + Double(pixels[i + 1]) + Double(pixels[i + 2])
            } / Double(rows.count)
        }
        // Two points wide each, so that a brush stroke is no edge.
        let wide = Int(2 * k), step = Int(3 * k)
        let soft = (0..<(w - wide)).map { x in columns[x..<(x + wide)].reduce(0, +) / Double(wide) }
        let changes = (0..<(soft.count - step)).map { abs(soft[$0 + step] - soft[$0]) }
        let most = changes.indices.max { changes[$0] < changes[$1] } ?? 0
        return (changes[most], Int(CGFloat(most) / k))
    }

    /// The mushaf opens where the reading is, however far down the sura (it stayed at the top).
    func testOpeningFarDownALongSura() {
        // Al-Baqara 282, taller than the screen: read up to there, as whoever reads in order comes to it; and with all
        // of the sura unread.
        for screen in ["reader-long-next", "reader-long"] {
            open(screen)
            let card = verse("٢٨٢")
            XCTAssertTrue(card.waitForExistence(timeout: 15), "the verse is in the list")
            // Its beginning, that is: taller than the screen, it opened in the middle.
            let begins = card.frame.minY
            XCTAssertGreaterThan(begins, index.frame.maxY, "it begins under the card, not over it")
            XCTAssertLessThan(begins, app.frame.height * 0.5, "and near the top")
            XCTAssertFalse(verse("١").exists, "not the top of the sura")
        }
    }

    /// At a sura's beginning the page is already where it rests: pulled down and let go, nothing has moved.
    func testOpeningASuraLeavesThePageAtRest() {
        for (screen, n) in [("reader", "٧٣"), ("reader-sura", "١"), ("reader-long-next", "٢٨٢")] {
            open(screen)
            let card = verse(n)
            XCTAssertTrue(card.waitForExistence(timeout: 15))
            sleep(2)
            let before = card.frame.minY
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: 120)), withVelocity: 400, thenHoldForDuration: 0.1)
            sleep(2)
            XCTAssertEqual(card.frame.minY, before, accuracy: 1.5, "\(screen) opened somewhere else than at its top")
        }
    }

    // MARK: The prayer pause

    /// The way a person gets there and back: Home's big button, then the back button. The painting's unseen part lay
    /// over it and took every press.
    func testThePauseCanBeLeft() {
        open("home-t2130")       // Isha has come and isn't ticked, so the big button offers the pause
        for _ in 1...2 {
            let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "وقفة")).firstMatch
            XCTAssertTrue(start.waitForExistence(timeout: 10))
            start.tap()
            let begin = app.buttons["بدء الوقفة"].firstMatch
            XCTAssertTrue(begin.waitForExistence(timeout: 10), "the pause opens")
            sleep(1)
            app.buttons["رجوع"].firstMatch.tap()
            XCTAssertTrue(gone(begin), "the back button goes back")
        }
        // The pause itself, running: the same picture under the same button.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "وقفة")).firstMatch.tap()
        app.buttons["بدء الوقفة"].firstMatch.tap()
        let done = app.buttons["أنهيتُ صلاتي"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        sleep(1)
        app.buttons["رجوع"].firstMatch.tap()
        XCTAssertTrue(gone(done), "the back button goes back while it runs")
    }

    // MARK: Setup's trial: the same swipe

    func testTheTrialReadsThreeVerses() {
        open("onboarding-try")
        let next = app.buttons["التالي"].firstMatch
        XCTAssertFalse(next.isEnabled)
        let stood = next.frame.midY
        for n in ["١", "٢", "٣"] {
            let card = verse(n)
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            drag(card, dx: n == "٢" ? -110 : 110, velocity: 260, hold: 0.2)
            XCTAssertTrue(gone(card), "verse \(n)")
        }
        sleep(1)
        XCTAssertTrue(next.isEnabled)
        XCTAssertEqual(next.frame.midY, stood, accuracy: 1, "it lights up where it stood")
        sleep(2)
    }

    /// A short sheet is as tall as what it says, so nothing in it slides. On iOS 27 it came out shorter than that, and
    /// a finger left the title up under the handle.
    func testShortSheetsHoldStill() {
        for (screen, title) in [("home-times", "مواقيت اليوم"), ("record", "سجلّك"), ("paywall-cantafford", "بلس مجانًا لك")] {
            open(screen)
            let heading = app.staticTexts[title].firstMatch
            XCTAssertTrue(heading.waitForExistence(timeout: 20), "\(screen) opens")
            sleep(2)
            let before = heading.frame.minY
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -120)), withVelocity: 300, thenHoldForDuration: 0.2)
            sleep(1)
            XCTAssertEqual(heading.frame.minY, before, accuracy: 1.5, "\(screen): the title stays where it was")
        }
    }

    // MARK: Page by page

    /// The page is named on the card, which reading on sends away: a tap brings it back.
    private func onPage(_ n: String, within s: TimeInterval = 5) -> Bool {
        if !index.waitForExistence(timeout: 3) { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap() }
        return anything(saying: "، صفحة \(n)").waitForExistence(timeout: s)
    }

    /// Down to the page's foot, and no further: one more swipe from there is the pull that turns the page. The last
    /// stretch goes in short drags, held at the end, too short to count as that pull.
    private func toFoot(of n: String) -> XCUIElement {
        let foot = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "قرأتُ صفحة \(n)")).firstMatch
        let bar = app.tabBars.firstMatch.frame.minY
        for _ in 0..<5 where !foot.exists || foot.frame.minY > bar {
            app.scrollViews.firstMatch.swipeUp(velocity: .slow)
            sleep(1)
            // Looked at only once it lies still: on a slow Mac the page was still gliding when it was read as short of
            // the foot, and the next swipe, from the foot by then, turned the page as it should.
            var was = CGFloat.infinity
            for _ in 0..<8 where foot.exists {
                let now = foot.frame.minY
                if abs(now - was) < 1 { break }
                was = now
                usleep(400_000)
            }
        }
        var last = CGFloat.infinity
        for _ in 0..<8 {
            let y = foot.frame.minY
            if abs(y - last) < 2 { break }
            last = y
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -70)), withVelocity: 200, thenHoldForDuration: 0.3)
            sleep(1)
        }
        return foot
    }

    /// The pull that turns the page, held past its foot.
    private func pullPastTheFoot() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28)),
                   withVelocity: 500, thenHoldForDuration: 0.8)
    }

    private func today(_ n: String) -> XCUIElement { anything(saying: "اليوم \(n) من") }

    /// A long, fast scroll into the end of the page is reading: it neither turns the page nor counts it.
    func testScrollingToTheEndDoesNotTurn() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        app.scrollViews.firstMatch.swipeUp(velocity: .fast)
        sleep(2)
        XCTAssertTrue(onPage("٢٤٤"), "still on the page")
        XCTAssertTrue(today("١٢").exists, "and nothing counted")
    }

    /// Resting a thumb at the foot, or nudging it, is not a pull.
    func testANudgeAtTheFootTurnsNothing() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        let foot = toFoot(of: "٢٤٤")
        // Its name and what to do stand clear of the tab bar and the blur over it (82 pt too low).
        if !index.exists { tapThePage() }
        bars(true, "the card and the tab bar at the foot")
        XCTAssertLessThan(foot.frame.minY + 70, app.tabBars.firstMatch.frame.minY - 40, "the next page's edge can be read")
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        for dy in [CGFloat(-12), -30, -50] {
            low.press(forDuration: 0.05, thenDragTo: low.withOffset(CGVector(dx: 0, dy: dy)), withVelocity: 150, thenHoldForDuration: 0.3)
            sleep(1)
        }
        XCTAssertTrue(onPage("٢٤٤"), "still on the page")
        XCTAssertTrue(today("١٢").exists, "and nothing counted")
    }

    func testPullingPastTheFootTurnsThePage() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        _ = toFoot(of: "٢٤٤")
        XCTAssertTrue(onPage("٢٤٤"), "coming to the foot turns nothing")
        pullPastTheFoot()
        sleep(2)
        XCTAssertTrue(onPage("٢٤٥"), "on the next page, and only the next")
        XCTAssertTrue(today("١٣").exists, "the page counts")
    }

    /// With the card and the bar away, the foot is the same place and the same pull.
    func testPullingWithTheWordsAlone() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        _ = toFoot(of: "٢٤٤")
        if index.exists { tapThePage() }
        bars(false, "the words alone at the foot")
        pullPastTheFoot()
        sleep(2)
        bars(false, "the next page comes without them")
        XCTAssertTrue(onPage("٢٤٥"), "on the next page, and only the next")
        XCTAssertTrue(today("١٣").exists, "the page counts")
    }

    /// The day's last page: it is said over the page and nothing comes back; the card says it too, once it is called.
    func testTheDayDoneIsSaidOnTheCard() {
        open("reader-pages-last")
        XCTAssertTrue(onPage("٢٥٢", within: 10))
        _ = toFoot(of: "٢٥٢")
        if index.exists { tapThePage() }
        bars(false, "the words alone on the day's last page")
        pullPastTheFoot()
        sleep(4)
        bars(false, "the day done, nothing comes over the words")
        tapThePage()
        bars(true, "called back, the card is there")
        XCTAssertTrue(anything(saying: "اكتملت قراءة اليوم").waitForExistence(timeout: 5), "and says so")
    }

    /// A sideways drag, however far, turns nothing.
    func testSidewaysTurnsNothing() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        app.scrollViews.firstMatch.swipeRight()
        app.scrollViews.firstMatch.swipeLeft()
        sleep(1)
        XCTAssertTrue(onPage("٢٤٤"), "still on the page")
        XCTAssertTrue(today("١٢").exists, "and nothing counted")
    }

    /// Pulled down at its top, the page before comes back, and nothing is counted; a small pull only bounces.
    func testPullingDownAtTheTopGoesBack() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: 50)), withVelocity: 200, thenHoldForDuration: 0.3)
        sleep(1)
        XCTAssertTrue(onPage("٢٤٤"), "a nudge turns nothing")
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: 330)), withVelocity: 500, thenHoldForDuration: 0.8)
        sleep(2)
        XCTAssertTrue(onPage("٢٤٣"), "on the page before, and only that")
        // As on one long sheet: what was over the page is the foot of the one before.
        let edge = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "صفحة ٢٤٤")).firstMatch
        XCTAssertTrue(edge.exists, "its foot")
        XCTAssertLessThan(edge.frame.minY, app.tabBars.firstMatch.frame.minY, "in sight")
        XCTAssertTrue(today("١٢").exists, "nothing counted")
    }

    /// «تراجُع» after a page marked by mistake: back on that page, and it isn't counted.
    func testTakingBackAPage() {
        open("reader-pages")
        XCTAssertTrue(onPage("٢٤٤", within: 10))
        // By its place: `tap()` looks the button up again after pressing it, and by then it is another page's.
        toFoot(of: "٢٤٤").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        XCTAssertTrue(onPage("٢٤٥"))
        XCTAssertTrue(today("١٣").waitForExistence(timeout: 5), "the page counts")
        app.buttons["تراجُع"].firstMatch.tap()
        XCTAssertTrue(today("١٢").waitForExistence(timeout: 5), "and is given back")
        XCTAssertTrue(onPage("٢٤٤"))
    }
}
