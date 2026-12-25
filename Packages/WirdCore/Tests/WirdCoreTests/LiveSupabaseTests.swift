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

    /// A relative whose date is already another, and a round finished after someone left. Before the migration of
    /// 24 Dec 2026 (SUPABASE_DAY_ENDS not set) the same calls must go through without an error, only without those.
    func testRelativesAbroadAndTheNextRoundsParts() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let urlString = env["SUPABASE_URL"], let url = URL(string: urlString), let key = env["SUPABASE_ANON_KEY"] else {
            throw XCTSkip("no live Supabase configured")
        }
        let migrated = env["SUPABASE_DAY_ENDS"] != nil
        let people = (0..<3).map { _ in SupabaseCircles(baseURL: url, anonKey: key, session: nil) { _ in } }
        let (a, b, c) = (people[0], people[1], people[2])
        let id = try await a.create(name: "اختبار", memberName: "أ", dedication: nil, maxMembers: 5, requestID: UUID().uuidString)
        let mine = try await a.myCircles(), code = try XCTUnwrap(mine.first?.code)
        _ = try await b.join(code: code, memberName: "ب")
        _ = try await c.join(code: code, memberName: "ج")

        let today = DayKey(Date())
        try await b.reportProgress(circleID: id, day: today.description, pages: 20, target: 20, streak: 0,
                                   dayEnds: Date().addingTimeInterval(5 * 3600))
        let here = try await a.myCircles(today: today.description)
        XCTAssertEqual(here.first?.members.map(\.todayPages).max(), 20, "the same date: always shown")
        let abroad = try await a.myCircles(today: today.next.description)
        XCTAssertEqual(abroad.first?.members.map(\.todayPages).max(), migrated ? 20 : 0, "their day still runs")
        try await b.reportProgress(circleID: id, day: today.description, pages: 20, target: 20, streak: 0,
                                   dayEnds: Date().addingTimeInterval(-3600))
        let over = try await a.myCircles(today: today.next.description)
        XCTAssertEqual(over.first?.members.map(\.todayPages).max(), 0, "and is over an hour later")

        func finish(_ who: SupabaseCircles) async throws {
            let me = try await who.userID()
            let houses = try await who.myCircles()
            for slot in houses.first?.khatmah ?? [] where slot.memberID == me && !slot.done {
                _ = try await who.setJuzDone(circleID: id, juz: slot.juz, done: true, khatmah: 0)
            }
        }
        try await finish(b)
        try await b.leave(circleID: id)
        try await finish(a)
        try await finish(c)
        let next = try await a.myCircles(), house = try XCTUnwrap(next.first)
        XCTAssertEqual(house.khatmahsCompleted, 1)
        XCTAssertFalse(house.khatmah.contains { $0.done })
        if migrated {
            let shares = Dictionary(grouping: house.khatmah) { $0.memberID ?? "nobody" }.mapValues(\.count)
            XCTAssertEqual(shares.values.sorted(), [15, 15], "thirty parts between the two who are left")
            XCTAssertEqual(try XCTUnwrap(house.finishedAt).timeIntervalSinceNow, 0, accuracy: 120, "the day it was finished")
            _ = try await b.join(code: code, memberName: "ب")
            let later = try await a.myCircles(), withB = try XCTUnwrap(later.first)
            XCTAssertEqual(withB.finishers.count, 2, "whoever comes afterwards wasn't in it")
            XCTAssertEqual(withB.finishers.flatMap { $0.finishedParts ?? [] }.isEmpty, false, "and who read which")
            let me = try await a.userID(), newcomer = try await b.userID(), theirs = try await b.myCircles()
            XCTAssertTrue(withB.hasJustFinished(for: me))
            XCTAssertEqual(theirs.first?.hasJustFinished(for: newcomer), false, "and finds the next one")
            let wrong = try? await b.join(code: "ZZZZ2222", memberName: "ب")
            XCTAssertNil(wrong, "a wrong code joins nothing")
            try await b.leave(circleID: id)
        }
        for who in [c, a] { try await who.leave(circleID: id) }
        for who in people { _ = try await who.deleteAccount() }
    }
}
