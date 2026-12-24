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

    func testTakingHoldOfItGoesOnFromWhereItIs() {
        for page in [1.0, 20, 60, 110] {
            XCTAssertEqual(PullResistance.page(finger: PullResistance.finger(page: page)), page, accuracy: 0.001)
        }
    }
}
