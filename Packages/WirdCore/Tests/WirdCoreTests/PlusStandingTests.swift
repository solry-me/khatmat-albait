import XCTest
@testable import WirdCore

final class PlusStandingTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func after(_ days: Double) -> Date { now.addingTimeInterval(days * 86_400) }
    private func standing(_ purchases: PlusPurchase...) -> PlusStanding { PlusStanding(purchases, now: now) }

    func testNothingBoughtIsNoPlus() {
        XCTAssertFalse(standing().active)
        XCTAssertNil(standing().trialEnds)
    }

    func testATrialIsPlusAndIsRemindedOfUntilItIsCancelled() {
        XCTAssertEqual(standing(.init(expires: after(7), freeTrial: true, renews: true)).trialEnds, after(7))
        let cancelled = standing(.init(expires: after(7), freeTrial: true, renews: false))
        XCTAssertTrue(cancelled.active, "the week goes on")
        XCTAssertNil(cancelled.trialEnds)
        // Offline the App Store may not say: better a reminder too many than a charge nobody expected.
        XCTAssertEqual(standing(.init(expires: after(7), freeTrial: true)).trialEnds, after(7))
    }

    func testAPaidYearHasNoTrialToEnd() {
        let paid = standing(.init(expires: after(300), renews: true))
        XCTAssertTrue(paid.active)
        XCTAssertNil(paid.trialEnds)
    }

    func testARefundEndsPlusButNotAnotherSubscription() {
        XCTAssertFalse(standing(.init(expires: after(300), revoked: true)).active)
        XCTAssertNil(standing(.init(expires: after(7), revoked: true, freeTrial: true)).trialEnds)
        XCTAssertTrue(standing(.init(expires: after(20), revoked: true), .init(expires: after(365))).active)
    }

    func testAPaymentBeingTriedAgainKeepsPlus() {
        // Its date has passed, and the App Store still counts it (the grace period).
        let late = standing(.init(expires: after(-2), renews: true))
        XCTAssertTrue(late.active)
        XCTAssertNil(standing(.init(expires: after(-2), freeTrial: true, renews: true)).trialEnds, "a trial that is over has no reminder")
    }
}
