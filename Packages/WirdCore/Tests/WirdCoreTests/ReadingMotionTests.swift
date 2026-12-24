import XCTest
@testable import WirdCore

final class ReadingMotionTests: XCTestCase {
    /// Runs a page through some places, answering as the reader does, and says whether the bars are away at the end.
    /// The card is 150 tall over a page whose top is -200, so its place is filled from -50.
    private func away(_ places: [Double], from start: Bool = false, top: Double = -200, end: Double = 3000, room: Double = 150) -> Bool {
        var motion = ReadingMotion(), hidden = start
        for y in places { if let answer = motion.moved(to: y, top: top, end: end, room: room, hidden: hidden) { hidden = answer } }
        return hidden
    }

    func testReadingOnSendsThemAway() {
        XCTAssertTrue(away([0, 10, 20, 30, 40]))
        XCTAssertFalse(away([0, 10, 20, 30]), "a nudge isn't reading on")
    }

    func testScrollingBackBringsThem() {
        XCTAssertFalse(away([500, 480, 460, 440], from: true))
        XCTAssertTrue(away([500, 490, 480, 470], from: true), "a waver isn't scrolling back")
        XCTAssertTrue(away([500, 480, 500, 480, 500, 480], from: true), "nor is a trembling hand, however long")
    }

    /// Where the card was, there is always something to read.
    func testTheirPlaceIsNeverLeftEmpty() {
        XCTAssertFalse(away([-200, -160, -120, -80, -60]), "read on a little from the top, its place isn't filled yet")
        XCTAssertTrue(away([-200, -160, -120, -80, -50]), "filled, they go")
        XCTAssertFalse(away([-40, -60, -76], from: true), "scrolled back until it would empty, they come, however short the way")
        XCTAssertTrue(away([-40, -60, -72], from: true), "the gap over the first line may show")
        XCTAssertFalse(away([-200], from: true), "taken to a page's top without them, they come at once")
        XCTAssertTrue(ReadingMotion.filled(at: 300, top: -200, room: 150))
        XCTAssertFalse(ReadingMotion.filled(at: -200, top: -200, room: 150))
    }

    func testRestStartsAgain() {
        var motion = ReadingMotion()
        func moved(_ y: Double) -> Bool? { motion.moved(to: y, top: -200, end: 3000, room: 150, hidden: false) }
        XCTAssertNil(moved(0))
        XCTAssertNil(moved(30))
        motion.rested()
        XCTAssertNil(moved(60), "a nudge and another nudge aren't reading on")
        motion.rested()
        // A verse was marked meanwhile and the list closed up under it: that jump isn't reading.
        motion.placed(at: 400, top: -200, end: 3000)
        XCTAssertNil(moved(420))
        XCTAssertEqual(moved(440), true)
    }

    /// A busy phone may show a whole drag in one step.
    func testOneLargeStepCounts() {
        var motion = ReadingMotion()
        motion.placed(at: 500, top: -200, end: 3000)
        XCTAssertEqual(motion.moved(to: 370, top: -200, end: 3000, room: 150, hidden: true), false)
        motion.placed(at: 500, top: -200, end: 3000)
        XCTAssertEqual(motion.moved(to: 620, top: -200, end: 3000, room: 150, hidden: false), true)
    }

    func testTheFootOfAPageKeepsThem() {
        XCTAssertFalse(away([2920, 2940, 2960, 3000, 3060]), "pulling the next page up moves nothing else")
        XCTAssertTrue(away([3000, 3060, 3000], from: true), "and letting go, the bounce back isn't scrolling back")
    }

    /// A page turned at its foot is counted, and loses the line that said how: shorter, it settles higher up.
    func testThePageShrinkingIsNotScrollingBack() {
        var motion = ReadingMotion()
        for y in [3000.0, 3040, 3060] { XCTAssertNil(motion.moved(to: y, top: -200, end: 3000, room: 150, hidden: true)) }
        for y in [3040.0, 2980, 2920] { XCTAssertNil(motion.moved(to: y, top: -200, end: 2920, room: 150, hidden: true)) }
    }

    func testAPageShorterThanTheScreen() {
        XCTAssertFalse(away([-200, -150, -100], end: -200))
        XCTAssertFalse(away([-200, -150, -100], end: -100), "nor one that scrolls less than the card is tall")
    }
}
