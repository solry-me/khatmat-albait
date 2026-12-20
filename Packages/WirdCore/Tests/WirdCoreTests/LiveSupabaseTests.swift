import Foundation
import XCTest
@testable import WirdCore

/// Runs against a real Supabase project only when SUPABASE_URL and SUPABASE_ANON_KEY are set
/// (see scripts/supabase_smoke.py for the same flow over raw HTTP). Skipped otherwise.
final class LiveSupabaseTests: XCTestCase {
    func testClientRoundTrip() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let urlString = env["SUPABASE_URL"], let url = URL(string: urlString), let key = env["SUPABASE_ANON_KEY"] else {
            throw XCTSkip("no live Supabase configured")
        }
        let a = SupabaseCircles(baseURL: url, anonKey: key, session: nil) { _ in }
        let b = SupabaseCircles(baseURL: url, anonKey: key, session: nil) { _ in }
        let code = KhatmahSplit.makeCode()
        let id = try await a.create(name: "اختبار", memberName: "أ", code: code, dedication: "لروح الوالد", maxMembers: 5)
        XCTAssertFalse(id.isEmpty)
        try await a.updateMe(circleID: id, avatar: "mama")
        let created = try await a.myCircles()
        let joinedID = try await b.join(code: try XCTUnwrap(created.first?.code).lowercased(), memberName: "ب")
        XCTAssertEqual(joinedID, id)
        let aID = try await a.userID()
        let today = DayKey(Date())
        try await b.reportProgress(circleID: joinedID, day: today.description, pages: 7, target: 21, streak: 3)
        let circles = try await a.myCircles(today: today.description)
        XCTAssertEqual(circles.count, 1)
        let c = try XCTUnwrap(circles.first)
        XCTAssertEqual(c.dedication, "لروح الوالد")
        XCTAssertEqual(c.members.count, 2)
        XCTAssertEqual(c.khatmah.count, 30)
        let bID = try XCTUnwrap(c.members.first { $0.id != aID }?.id)
        XCTAssertEqual(c.members.first { $0.id == bID }?.todayPages, 7)
        XCTAssertEqual(c.members.first { $0.id != bID }?.avatar, "mama")
        let other = try await a.myCircles(today: today.next.description)
        XCTAssertEqual(other.first?.members.first { $0.id == bID }?.todayPages, 0, "stale day shows 0")
        let mine = try XCTUnwrap(c.khatmah.first { $0.memberID == bID })
        let stale = try await b.releaseJuz(circleID: c.id, juz: mine.juz, khatmah: c.khatmahsCompleted + 1)
        XCTAssertFalse(stale, "a release for another round is refused")
        let released = try await b.releaseJuz(circleID: c.id, juz: mine.juz, khatmah: c.khatmahsCompleted)
        XCTAssertTrue(released)
        try await a.takeJuz(circleID: c.id, juz: mine.juz)
        let after = try await b.myCircles()
        XCTAssertEqual(after.first?.khatmah.first { $0.juz == mine.juz }?.memberID, after.first?.ownerID)
        try await b.leave(circleID: c.id)
        try await a.leave(circleID: c.id)
        let none = try await a.myCircles()
        XCTAssertTrue(none.isEmpty)
        // Leave no test accounts on the live project.
        try await a.deleteAccount()
        try await b.deleteAccount()
    }
}
