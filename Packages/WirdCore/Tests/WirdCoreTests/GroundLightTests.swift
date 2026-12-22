import XCTest
@testable import WirdCore

final class GroundLightTests: XCTestCase {
    private func run(_ f: inout TiltFilter, _ gx: Double, _ gy: Double, seconds: Double, step: Double = 1 / 30) {
        for _ in 0..<Int(seconds / step) { f.feed(gravityX: gx, gravityY: gy, dt: step) }
    }

    func testHeldStillAtAnyAngleTheLightIsCentred() {
        for held in [(0.0, -0.7), (0.4, -0.2), (-0.9, 0.1)] {
            var f = TiltFilter()
            run(&f, held.0, held.1, seconds: 3)
            XCTAssertTrue(f.isAtRest)
        }
    }

    func testATiltIsAnsweredAtOnceThenSettles() {
        var f = TiltFilter()
        run(&f, 0, -0.7, seconds: 1)
        run(&f, 0.3, -0.7, seconds: 0.3)
        XCTAssertGreaterThan(f.x, 0.5)
        XCTAssertFalse(f.isAtRest)
        run(&f, 0.3, -0.7, seconds: 14)
        XCTAssertTrue(f.isAtRest, "\(f.x)")
        // And back the other way.
        run(&f, 0, -0.7, seconds: 0.3)
        XCTAssertLessThan(f.x, -0.5)
    }

    func testItStaysInBoundsAndIgnoresNonsense() {
        var f = TiltFilter()
        run(&f, 0, 0, seconds: 0.5)
        run(&f, 1, -1, seconds: 0.5)
        XCTAssertLessThanOrEqual(abs(f.x), 1)
        XCTAssertLessThanOrEqual(abs(f.y), 1)
        let before = f
        f.feed(gravityX: .nan, gravityY: 0, dt: 0.03)
        f.feed(gravityX: 0, gravityY: 0, dt: 0)
        XCTAssertEqual(f, before)
        // Back from the background, held another way: no leap.
        f.feed(gravityX: -0.8, gravityY: 0.2, dt: 40)
        XCTAssertTrue(f.isAtRest)
    }

    func testTheSwellRisesFastFallsSlowlyAndEnds() {
        XCTAssertEqual(GroundLight.swell(after: -1), 0)
        XCTAssertEqual(GroundLight.swell(after: 0), 0)
        XCTAssertEqual(GroundLight.swell(after: GroundLight.swellLength), 0)
        let samples = stride(from: 0.0, through: GroundLight.swellLength, by: 0.02).map(GroundLight.swell)
        XCTAssertEqual(samples.max()!, 1, accuracy: 0.02)
        XCTAssertLessThan(samples.firstIndex(of: samples.max()!)!, samples.count / 4)
        XCTAssertTrue(samples.allSatisfy { (0...1).contains($0) })
    }

    func testEveryHourHasItsLight() {
        for painting in GroundTone.Painting.allCases {
            for frame in SkyFrame.allCases {
                let still = GroundLight.pools(painting, at: .still(frame)), own = GroundLight.pools(painting, frame)
                XCTAssertEqual(still.left, own.left); XCTAssertEqual(still.right, own.right)
                XCTAssertNotEqual(own.left, own.right)
            }
        }
    }
}
