import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import WirdCore

/// Answers requests in order and keeps what was asked.
private final class ScriptedHTTP: URLProtocol {
    static let lock = NSLock()
    static var replies: [(Int, String)] = []
    static var asked: [(path: String, body: [String: Any])] = []

    static func reset(_ queue: [(Int, String)]) { lock.lock(); replies = queue; asked = []; lock.unlock() }
    static func seen() -> [(path: String, body: [String: Any])] { lock.lock(); defer { lock.unlock() }; return asked }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        // On Apple platforms the body arrives as a stream, not `httpBody` (Linux keeps it).
        var data = request.httpBody ?? Data()
        if data.isEmpty, let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
            stream.close()
        }
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        Self.lock.lock()
        Self.asked.append((request.url?.lastPathComponent ?? "", body))
        let reply = Self.replies.isEmpty ? (503, "nothing left") : Self.replies.removeFirst()
        Self.lock.unlock()
        let http = HTTPURLResponse(url: request.url!, statusCode: reply.0, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.1.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

/// The launch review of the family house (24 Dec 2026).
final class FamilySyncTests: XCTestCase {
    private func client() -> SupabaseCircles {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ScriptedHTTP.self]
        return SupabaseCircles(baseURL: URL(string: "https://circles.invalid")!, anonKey: "anon",
                               session: .init(accessToken: "a", refreshToken: "r", userID: "me", expiresAt: .distantFuture),
                               urlSession: URLSession(configuration: config)) { _ in }
    }

    private func house(round: Int = 0, holder: String?, done: Bool = false) -> String {
        """
        [{"id":"house","name":"one","code":"K7Q2MXAF","khatmahs_completed":\(round),"my_member_id":"mine","created_by":"other",
          "members":[{"id":"mine","name":"a","today_pages":0,"today_target":0},{"id":"other","name":"b","today_pages":0,"today_target":0}],
          "juz":[{"juz":25,"user_id":\(holder.map { "\"\($0)\"" } ?? "null"),"done":\(done)}]}]
        """
    }

    // MARK: A part read while the house shared its parts out again

    func testAReadPartIsTakenFromItsNewHolderAndTicked() async throws {
        ScriptedHTTP.reset([(200, house(holder: "other")), (200, "true"), (200, "true")])
        let ticked = try await client().reclaimJuz(circleID: "house", juz: 25, khatmah: 0)
        XCTAssertTrue(ticked)
        let seen = ScriptedHTTP.seen()
        XCTAssertEqual(seen.map(\.path), ["my_circles", "take_juz", "set_juz_done"])
        XCTAssertEqual(seen[1].body["expected"] as? String, "other", "from the holder on the server now")
        XCTAssertEqual(seen[1].body["expected_khatmah"] as? Int, 0)
        XCTAssertEqual(seen[2].body["d"] as? Bool, true)
    }

    func testAPartWithNoHolderOrBackWithTheReader() async throws {
        ScriptedHTTP.reset([(200, house(holder: nil)), (200, "true"), (200, "true")])
        let free = try await client().reclaimJuz(circleID: "house", juz: 25, khatmah: 0)
        XCTAssertTrue(free)
        XCTAssertTrue(ScriptedHTTP.seen()[1].body["expected"] is NSNull)
        // Taken last time, and the reply to the tick was lost: only the tick is left to do.
        ScriptedHTTP.reset([(200, house(holder: "mine")), (200, "true")])
        let mine = try await client().reclaimJuz(circleID: "house", juz: 25, khatmah: 0)
        XCTAssertTrue(mine)
        XCTAssertEqual(ScriptedHTTP.seen().map(\.path), ["my_circles", "set_juz_done"])
    }

    func testNothingIsTakenOnceTheRoundMovedOrARelativeReadIt() async throws {
        for reply in [house(round: 1, holder: "other"), house(holder: "other", done: true), "[]"] {
            ScriptedHTTP.reset([(200, reply)])
            let ticked = try await client().reclaimJuz(circleID: "house", juz: 25, khatmah: 0)
            XCTAssertFalse(ticked)
            XCTAssertEqual(ScriptedHTTP.seen().map(\.path), ["my_circles"], "a look, never a take")
        }
    }

    /// Someone joins or leaves between the look, the take and the tick: the part moves again, and was read all the same.
    func testAPartThatMovesAgainMeanwhileIsLookedForAgain() async throws {
        ScriptedHTTP.reset([(200, house(holder: "other")), (200, "false"), (200, house(holder: nil)), (200, "true"), (200, "false"),
                            (200, house(holder: "mine")), (200, "true")])
        let ticked = try await client().reclaimJuz(circleID: "house", juz: 25, khatmah: 0)
        XCTAssertTrue(ticked)
        XCTAssertEqual(ScriptedHTTP.seen().map(\.path),
                       ["my_circles", "take_juz", "my_circles", "take_juz", "set_juz_done", "my_circles", "set_juz_done"])
        // Never for ever.
        ScriptedHTTP.reset(Array(repeating: [(200, house(holder: "other")), (200, "false")], count: 9).flatMap { $0 })
        let never = try await client().reclaimJuz(circleID: "house", juz: 25, khatmah: 0)
        XCTAssertFalse(never)
        XCTAssertEqual(ScriptedHTTP.seen().count, 6)
    }

    // MARK: When a reading day ends

    private let ends = Date(timeIntervalSince1970: 1_803_006_000)     // 2027-02-19T03:00:00Z

    func testAReportSaysWhenItsDayEnds() async throws {
        ScriptedHTTP.reset([(204, "")])
        try await client().reportProgress(circleID: "house", day: "2027-02-18", pages: 4, target: 5, streak: 0, dayEnds: ends)
        XCTAssertEqual(ScriptedHTTP.seen().first?.body["day_ends"] as? String, "2027-02-19T03:00:00Z")
        ScriptedHTTP.reset([(204, "")])
        try await client().reportProgress(circleID: "house", day: "2027-02-18", pages: 4, target: 5, streak: 0)
        XCTAssertNil(ScriptedHTTP.seen().first?.body["day_ends"])
    }

    /// The live server doesn't know the column yet: the report still arrives, and it isn't asked
    /// twice for every page read.
    func testAServerWithoutTheColumnStillGetsTheReport() async throws {
        let unknown = #"{"code":"PGRST204","message":"Could not find the 'day_ends' column of 'circle_members' in the schema cache"}"#
        ScriptedHTTP.reset([(400, unknown), (204, ""), (204, ""), (204, "")])
        let remote = client()
        try await remote.reportProgress(circleID: "house", day: "2027-02-18", pages: 4, target: 5, streak: 0, dayEnds: ends)
        try await remote.reportProgress(circleID: "house", day: "2027-02-18", pages: 5, target: 5, streak: 0, dayEnds: ends)
        try await remote.reportProgress(circleID: "house", day: "2027-02-19", pages: 1, target: 5, streak: 0, dayEnds: ends)
        let seen = ScriptedHTTP.seen()
        XCTAssertEqual(seen.map { $0.body["day_ends"] != nil }, [true, false, false, true], "offered again the next day")
        XCTAssertEqual(seen.map { $0.body["today_pages"] as? Int }, [4, 4, 5, 1])
    }

    func testAFailingServerIsNotTakenForOneWithoutTheColumn() async throws {
        ScriptedHTTP.reset([(503, "down"), (204, "")])
        let remote = client()
        do {
            try await remote.reportProgress(circleID: "house", day: "2027-02-18", pages: 4, target: 5, streak: 0, dayEnds: ends)
            XCTFail("the report didn't arrive")
        } catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .http(503, "down")) }
        try await remote.reportProgress(circleID: "house", day: "2027-02-18", pages: 4, target: 5, streak: 0, dayEnds: ends)
        XCTAssertEqual(ScriptedHTTP.seen().map { $0.body["day_ends"] != nil }, [true, true])
    }

    func testTheSharedEndKeepsTheMinuteOfFajrOnThePhone() {
        let riyadh = TimeZone(identifier: "Asia/Riyadh")!
        let day = DayKey(year: 2027, month: 2, day: 18)
        for minute in [5 * 60, 5 * 60 + 17, 5 * 60 + 59] {
            XCTAssertEqual(WirdClock(timeZone: riyadh, resetMinute: minute).sharedEnd(of: day).formatted(.iso8601), "2027-02-19T02:00:00Z")
        }
        XCTAssertEqual(WirdClock(timeZone: riyadh).sharedEnd(of: day).formatted(.iso8601), "2027-02-18T21:00:00Z")
        // A half-hour zone: never later than the day's real end.
        let kabul = WirdClock(timeZone: TimeZone(identifier: "Asia/Kabul")!)
        XCTAssertEqual(kabul.sharedEnd(of: day).formatted(.iso8601), "2027-02-18T19:00:00Z")
        XCTAssertLessThanOrEqual(kabul.sharedEnd(of: day), kabul.start(of: day.next))
    }

    // MARK: Looking again, and saying what happened

    func testTheFamilyScreenAsksLessOftenOnlyWhileTheServerFails() {
        var pace = SyncPace()
        XCTAssertEqual(pace.pause, 20)
        var pauses: [TimeInterval] = []
        for _ in 0..<6 { pace.looked(failing: true); pauses.append(pace.pause) }
        XCTAssertEqual(pauses, [40, 80, 160, 300, 300, 300])
        for _ in 0..<2_000 { pace.looked(failing: true) }
        XCTAssertEqual(pace.pause, 300)
        pace.looked(failing: false)
        XCTAssertEqual(pace.pause, 20)
    }

    func testAPhoneWithoutAConnectionIsNotAFailingServer() {
        for error: Error in [SupabaseCircles.Failure.http(402, ""), SupabaseCircles.Failure.http(503, ""),
                             SupabaseCircles.Failure.decoding, URLError(.timedOut)] {
            XCTAssertTrue(SupabaseCircles.serverIsFailing(error), "\(error)")
        }
        for error: Error in [URLError(.notConnectedToInternet), URLError(.networkConnectionLost), CancellationError(),
                             SupabaseCircles.Failure.authLost] {
            XCTAssertFalse(SupabaseCircles.serverIsFailing(error), "\(error)")
        }
    }

    /// A join that failed speaks over it, or the sync that raised it isn't over: the tab is open, and it isn't on it yet.
    func testANoticeUnderOtherWordsHasNotBeenRead() {
        let now = Date(timeIntervalSince1970: 1_803_000_000)
        var notice = SyncNotice()
        notice.raise("removed")
        notice.seen("no connection", at: now)
        notice.seen(nil, at: now)
        XCTAssertEqual(notice.unseen, "removed")
        XCTAssertEqual(notice.standing(at: now.addingTimeInterval(3600)), "removed", "however long it takes")
        notice.seen("removed", at: now.addingTimeInterval(3600))
        XCTAssertNil(notice.unseen)
        XCTAssertNil(notice.standing(at: now.addingTimeInterval(3600 + SyncNotice.stands)))
    }

    func testANoticeStandsLongEnoughToBeRead() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var notice = SyncNotice()
        XCTAssertNil(notice.standing(at: now))
        notice.raise("moved")
        XCTAssertEqual(notice.standing(at: now.addingTimeInterval(3_600)), "moved", "met on Home: it waits for the family screen")
        XCTAssertEqual(notice.unseen, "moved", "and is kept, should the app be closed first")
        notice.seen(notice.unseen, at: now)
        XCTAssertNil(notice.unseen)
        notice.seen("moved", at: now.addingTimeInterval(25))
        XCTAssertEqual(notice.standing(at: now.addingTimeInterval(20)), "moved", "the next poll keeps it")
        XCTAssertNil(notice.standing(at: now.addingTimeInterval(40)), "the one after lets it go")
        XCTAssertNil(notice.standing(at: now.addingTimeInterval(-7_200)), "nor does a clock set back hold it")
        notice.raise("ended")
        XCTAssertEqual(notice.standing(at: now), "ended", "the newest wins")
        notice.answered()
        XCTAssertEqual(notice.unseen, "ended", "a part ticked in the mushaf doesn't answer what no one has read")
        notice.raise("refused")
        notice.raise("refused")
        XCTAssertEqual(notice.unseen, "ended\nrefused", "nor does the next one take its place")
        notice.raise("ended", again: true)
        XCTAssertEqual(notice.unseen, "ended\nrefused\nended", "two houses of one name are two pieces of news")
        notice.seen(notice.unseen, at: now)
        notice.answered()
        XCTAssertNil(notice.standing(at: now), "read, it is answered by trying again")
        notice.raise("ended")
        notice.clear()
        XCTAssertNil(notice.standing(at: now))
    }
}
