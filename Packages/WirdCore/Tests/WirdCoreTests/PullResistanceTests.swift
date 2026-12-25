import XCTest
@testable import WirdCore

final class PullResistanceTests: XCTestCase {
    func testItSlowsAndNeverTurnsBack() {
        var last = 0.0, step = Double.infinity
        for finger in stride(from: 5.0, through: 900, by: 5) {
            let page = PullResistance.page(finger: finger)
            XCTAssertGreaterThan(page, last, "always on, at \(finger)")
            XCTAssertLessThan(page - last, step, "and less each time, at \(finger)")
            (step, last) = (page - last, page)
        }
        XCTAssertLessThan(last, PullResistance.limit)
        XCTAssertGreaterThan(PullResistance.page(finger: 100), 35, "it gives at first")
    }

    /// Caught in its bounce, wherever that is: no jump, on with the finger, and back with it.
    func testCaughtOnItsWayBack() {
        for caught in [0.5, 8, 40, 120, 149, 260] {
            XCTAssertEqual(PullResistance.page(caught: caught, moved: 0), caught)
            XCTAssertEqual(PullResistance.page(caught: caught, moved: 0.01), caught, accuracy: 0.02, "no jump at \(caught)")
            XCTAssertEqual(PullResistance.page(caught: caught, moved: -caught), 0, accuracy: 0.001, "back with the finger from \(caught)")
            var last = -Double.infinity
            for moved in stride(from: -caught, through: 600, by: 3) {
                let page = PullResistance.page(caught: caught, moved: moved)
                XCTAssertGreaterThan(page, last, "always the finger's way, from \(caught) by \(moved)")
                last = page
            }
        }
    }

    /// A pull that began at the top is the same one, whichever way it is worked out.
    func testFromTheTopItIsTheSamePull() {
        for moved in [10.0, 90, 400] {
            XCTAssertEqual(PullResistance.page(caught: 0, moved: moved), PullResistance.page(finger: moved), accuracy: 0.001)
        }
    }
}
