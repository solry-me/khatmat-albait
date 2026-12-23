import XCTest
@testable import WirdCore

final class ReadingMotionTests: XCTestCase {
    /// Runs a page through some places, answering as the reader does, and says whether the bars are away at the end.
    private func away(_ places: [Double], from start: Bool = false, top: Double = -200, end: Double = 3000) -> Bool {
        var motion = ReadingMotion(), hidden = start
        for y in places { if let answer = motion.moved(to: y, top: top, end: end, hidden: hidden) { hidden = answer } }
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

    func testRestStartsAgain() {
        var motion = ReadingMotion()
        XCTAssertNil(motion.moved(to: 0, top: -200, end: 3000, hidden: false))
        XCTAssertNil(motion.moved(to: 30, top: -200, end: 3000, hidden: false))
        motion.rested()
        // A verse was marked meanwhile and the list closed up under it: that jump isn't reading.
        XCTAssertNil(motion.moved(to: 400, top: -200, end: 3000, hidden: false))
        XCTAssertNil(motion.moved(to: 420, top: -200, end: 3000, hidden: false))
    }

    func testTheFootOfAPageKeepsThem() {
        XCTAssertFalse(away([2920, 2940, 2960, 3000, 3060]), "pulling the next page up moves nothing else")
        XCTAssertTrue(away([3000, 3060, 3000], from: true), "and letting go, the bounce back isn't scrolling back")
    }

    func testPulledDownAtTheTopTheyCome() {
        XCTAssertFalse(away([-59, -70, -90], from: true, top: -59), "a new page, read without them, begins at its top")
        XCTAssertTrue(away([-59, -65], from: true, top: -59))
    }

    func testBackAtTheTopTheyComeHoweverShortTheWay() {
        XCTAssertFalse(away([-155, -170, -190, -200], from: true))
        XCTAssertTrue(away([-155, -170, -190], from: true), "not yet at the top")
        XCTAssertTrue(away([-200, -200], from: true), "nor by resting there")
    }

    /// A page turned at its foot is counted, and loses the line that said how: shorter, it settles higher up.
    func testThePageShrinkingIsNotScrollingBack() {
        var motion = ReadingMotion()
        for y in [3000.0, 3040, 3060] { XCTAssertNil(motion.moved(to: y, top: -200, end: 3000, hidden: true)) }
        for y in [3040.0, 2980, 2920] { XCTAssertNil(motion.moved(to: y, top: -200, end: 2920, hidden: true)) }
    }

    func testAPageShorterThanTheScreen() {
        XCTAssertFalse(away([-200, -150, -100], end: -200))
    }

    /// Going away, they give their room back and the top moves: that isn't scrolling either.
    func testTheirOwnRoomIsNotAMovement() {
        var motion = ReadingMotion()
        for y in [-200.0, -180, -160] { _ = motion.moved(to: y, top: -200, end: 3000, hidden: false) }
        XCTAssertEqual(motion.moved(to: -150, top: -200, end: 3000, hidden: false), true)
        XCTAssertNil(motion.moved(to: -59, top: -59, end: 3000, hidden: true))
        XCTAssertNil(motion.moved(to: -50, top: -59, end: 3000, hidden: true))
    }
}
