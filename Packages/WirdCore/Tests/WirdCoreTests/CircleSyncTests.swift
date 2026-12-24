import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import WirdCore

private final class CircleHTTP: URLProtocol {
    static let lock = NSLock()
    static var requests: [URLRequest] = []
    static var response: (Int, String) = (503, "offline")

    static func reset(status: Int, body: String) {
        lock.lock(); defer { lock.unlock() }
        requests = []; response = (status, body)
    }
    static func captured() -> [URLRequest] { lock.lock(); defer { lock.unlock() }; return requests }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        // On Apple platforms the body arrives as a stream, not `httpBody` (Linux keeps it), so
        // read it back into the captured request.
        var captured = request
        if captured.httpBody == nil, let stream = captured.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
            stream.close()
            captured.httpBody = data
        }
        Self.lock.lock()
        Self.requests.append(captured)
        let response = Self.response
        Self.lock.unlock()
        // Keep overlapping userID calls in flight together, without real network access.
        Thread.sleep(forTimeInterval: 0.05)
        let http = HTTPURLResponse(url: request.url!, statusCode: response.0, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(response.1.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class CircleSyncTests: XCTestCase {
    private func client(expired: Bool = false, saved: Bool = true) -> SupabaseCircles {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [CircleHTTP.self]
        let session = SupabaseCircles.Session(accessToken: "old-access", refreshToken: "old-refresh", userID: "same-user",
                                              expiresAt: expired ? .distantPast : .distantFuture)
        return SupabaseCircles(baseURL: URL(string: "https://circles.invalid")!, anonKey: "test-anon",
                               session: saved ? session : nil, urlSession: URLSession(configuration: config)) { _ in }
    }
    func testFailedRefreshNeverSignsUpAndCanRetry() async throws {
        CircleHTTP.reset(status: 503, body: "offline")
        let remote = client(expired: true)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<12 { group.addTask { do { _ = try await remote.userID(); XCTFail("refresh should fail") } catch {} } }
        }
        XCTAssertEqual(CircleHTTP.captured().count, 1, "single-flight refresh")
        XCTAssertEqual(CircleHTTP.captured().first?.url?.path, "/auth/v1/token")
        let retained = await remote.session
        XCTAssertEqual(retained?.userID, "same-user")
        CircleHTTP.reset(status: 200, body: """
        {"access_token":"new-access","refresh_token":"new-refresh","expires_in":3600,"user":{"id":"same-user"}}
        """)
        let user = try await remote.userID()
        XCTAssertEqual(user, "same-user")
        XCTAssertEqual(CircleHTTP.captured().first?.url?.path, "/auth/v1/token")
    }
    func testRefreshCannotRebindPendingWorkToAnotherAccount() async throws {
        CircleHTTP.reset(status: 200, body: """
        {"access_token":"access","refresh_token":"refresh","expires_in":3600,"user":{"id":"other"}}
        """)
        let remote = client(expired: true)
        do { _ = try await remote.userID(); XCTFail("unexpected account change") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .decoding) }
        let retained = await remote.session
        XCTAssertEqual(retained?.userID, "same-user")
    }
    /// Joining waits on its answers with a spinner: a line that is down is known in seconds, not minutes.
    func testNoRequestWaitsAWholeMinute() async {
        CircleHTTP.reset(status: 503, body: "offline")
        _ = try? await client(expired: false).join(code: "K7Q2MXAF", memberName: "عبدالله")
        _ = try? await client(expired: false).myCircles(today: "2027-02-10")
        _ = try? await client(expired: false, saved: false).userID()
        let waits = CircleHTTP.captured().map(\.timeoutInterval)
        XCTAssertGreaterThanOrEqual(waits.count, 3)
        XCTAssertTrue(waits.allSatisfy { $0 <= 20 }, "\(waits)")
    }
    func testConcurrentInitialSignInIsSingleFlight() async throws {
        CircleHTTP.reset(status: 200, body: """
        {"access_token":"new-access","refresh_token":"new-refresh","expires_in":3600,"user":{"id":"new-user"}}
        """)
        let remote = client(saved: false)
        try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<12 { group.addTask { try await remote.userID() } }
            for try await id in group { XCTAssertEqual(id, "new-user") }
        }
        XCTAssertEqual(CircleHTTP.captured().count, 1)
        XCTAssertEqual(CircleHTTP.captured().first?.url?.path, "/auth/v1/signup")
    }
    func testNullJoinFailsAndNormalizesPastedCode() async throws {
        CircleHTTP.reset(status: 200, body: "null")
        do { _ = try await client().join(code: "k7q2 - mxaf", memberName: "me"); XCTFail("null is a miss") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .codeNotFound) }
        let body = try XCTUnwrap(CircleHTTP.captured().first?.httpBody)
        let args = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: String])
        XCTAssertEqual(args["invite_code"], "K7Q2MXAF")
    }
    func testSavedSessionAloneDoesNotConfirmMembership() async throws {
        let remote = client()
        CircleHTTP.reset(status: 200, body: """
        {"stamp":"a","houses":[{"id":"missing","name":"one","code":"K7Q2MXAF","khatmahs_completed":0},
         {"id":"other","name":"two","code":"K7Q2MXAG","khatmahs_completed":0,
          "members":[{"id":"other-user","name":"a","day":"","today_pages":0,"today_target":0,"streak":0}]},
         {"id":"mine","name":"three","code":"K7Q2MXAH","khatmahs_completed":0,
          "members":[{"id":"same-user","name":"b","day":"","today_pages":0,"today_target":0,"streak":0}]}]}
        """)
        let houses = try await remote.myCircles()
        XCTAssertEqual(houses.map(\.id), ["mine"])
        CircleHTTP.reset(status: 200, body: #"{"stamp":"b","houses":[]}"#)
        let empty = try await remote.myCircles()
        XCTAssertTrue(empty.isEmpty)
    }
    func testRosterUsesHouseIDsAndOnlyMapsSelf() async throws {
        CircleHTTP.reset(status: 200, body: """
        {"stamp":"a","houses":[{"id":"house","name":"one","code":"K7Q2MXAF","khatmahs_completed":0,
          "my_member_id":"mine","created_by":"mine",
          "members":[{"id":"mine","name":"a","today_pages":4,"today_target":5},
                     {"id":"other","name":"b","today_pages":0,"today_target":0}],
          "parts":"0+ 1 -"}]}
        """)
        let houses = try await client().myCircles(today: "2027-02-19")
        let house = try XCTUnwrap(houses.first)
        XCTAssertEqual(house.members.map(\.id), ["same-user", "other"])
        XCTAssertEqual(house.ownerID, "same-user")
        XCTAssertEqual(house.khatmah.map(\.memberID), ["same-user", "other", nil])
        XCTAssertEqual(house.khatmah.map(\.done), [true, false, false])
        XCTAssertEqual(house.khatmah.map(\.juz), [1, 2, 3])
        XCTAssertEqual(house.members.first?.todayPages, 4)
        XCTAssertEqual(house.members.first?.streak, 0)
        let body = try XCTUnwrap(CircleHTTP.captured().first?.httpBody)
        XCTAssertEqual(try JSONDecoder().decode([String: String?].self, from: body), ["viewer_day": "2027-02-19", "known": nil])
    }
    func testMembershipWritesUseOnlyTheCreatedOrJoinedHouse() async throws {
        let remote = client()
        let first = UUID().uuidString.lowercased()
        let second = UUID().uuidString.lowercased()
        CircleHTTP.reset(status: 200, body: "\"\(first)\"")
        let created = try await remote.create(name: "house", memberName: "me", dedication: nil, maxMembers: 5)
        XCTAssertEqual(created, first)
        CircleHTTP.reset(status: 200, body: "\"\(second)\"\n")
        let joined = try await remote.join(code: "K7Q2MXAF", memberName: "me")
        XCTAssertEqual(joined, second)
        CircleHTTP.reset(status: 204, body: "")
        try await remote.updateMe(circleID: created, avatar: "mama")
        try await remote.reportProgress(circleID: joined, day: "2027-02-19", pages: 7, target: 10, streak: 0)
        let requests = CircleHTTP.captured()
        XCTAssertEqual(requests.count, 2)
        for (request, id) in zip(requests, [first, second]) {
            XCTAssertEqual(request.httpMethod, "PATCH")
            let url = try XCTUnwrap(request.url)
            XCTAssertEqual(url.path, "/rest/v1/circle_members")
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            XCTAssertEqual(query, [URLQueryItem(name: "user_id", value: "eq.same-user"),
                                   URLQueryItem(name: "circle_id", value: "eq.\(id)")])
        }
    }
    func testMalformedMembershipRepliesFailClosed() async throws {
        CircleHTTP.reset(status: 200, body: #""invalid""#)
        let remote = client()
        do { _ = try await remote.join(code: "K7Q2MXAF", memberName: "me"); XCTFail("expected UUID") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .decoding) }
        do { _ = try await remote.create(name: "house", memberName: "me", dedication: nil, maxMembers: 5); XCTFail("expected UUID") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .decoding) }
    }
    func testAServerNotYetMigratedIsAskedForTheWholeList() async throws {
        CircleHTTP.reset(status: 404, body: #"{"code":"PGRST202"}"#)
        let remote = client()
        do { _ = try await remote.myCircles(today: "2027-02-19"); XCTFail("both asks fail here") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .http(404, #"{"code":"PGRST202"}"#)) }
        XCTAssertEqual(CircleHTTP.captured().compactMap { $0.url?.lastPathComponent }, ["my_circles_since", "my_circles"])
        CircleHTTP.reset(status: 200, body: """
        [{"id":"house","name":"one","code":"K7Q2MXAF","khatmahs_completed":0,"my_member_id":"mine","created_by":"mine",
          "members":[{"id":"mine","name":"a","today_pages":4,"today_target":5}],"juz":[{"juz":1,"user_id":"mine","done":true}]}]
        """)
        let houses = try await remote.myCircles(today: "2027-02-19")
        XCTAssertEqual(houses.first?.khatmah, [JuzSlot(juz: 1, memberID: "same-user", done: true)])
        XCTAssertEqual(CircleHTTP.captured().compactMap { $0.url?.lastPathComponent }, ["my_circles"], "asked that way from then on")
    }
    func testDeletionNeverSignsUpAndRefusesUnreadableCredentials() async throws {
        CircleHTTP.reset(status: 200, body: "")
        let none = try await client(saved: false).deleteExistingAccount()
        XCTAssertNil(none, "no saved account: nothing to delete")
        XCTAssertTrue(CircleHTTP.captured().isEmpty, "must not sign up just to delete")
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [CircleHTTP.self]
        let locked = SupabaseCircles(baseURL: URL(string: "https://circles.invalid")!, anonKey: "test-anon",
                                     session: .init(accessToken: "", refreshToken: "", userID: "", expiresAt: .distantPast),
                                     urlSession: URLSession(configuration: config)) { _ in }
        do { _ = try await locked.deleteExistingAccount(); XCTFail("unreadable credentials are not absence") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .decoding) }
        XCTAssertTrue(CircleHTTP.captured().isEmpty)
        let remote = client()
        let deleted = try await remote.deleteExistingAccount()
        XCTAssertEqual(deleted, "same-user")
        XCTAssertEqual(CircleHTTP.captured().map { $0.url?.path }, ["/rest/v1/rpc/delete_my_account"])
        let forgotten = await remote.session
        XCTAssertNil(forgotten)
    }
    func testProgressSendsNoStreakAndCompletionTargetsRound() async throws {
        CircleHTTP.reset(status: 200, body: "true")
        let remote = client()
        try await remote.reportProgress(circleID: "circle", day: "2027-02-19", pages: 0, target: 0, streak: 90)
        let accepted = try await remote.setJuzDone(circleID: "circle", juz: 30, done: true, khatmah: 4)
        XCTAssertTrue(accepted)
        let requests = CircleHTTP.captured()
        let report = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(requests[0].httpBody)) as? [String: Any])
        XCTAssertNil(report["streak"])
        XCTAssertNil(report["updated_at"])
        XCTAssertEqual(report["today_target"] as? Int, 0)
        let done = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(requests[1].httpBody)) as? [String: Any])
        XCTAssertEqual(done["expected_khatmah"] as? Int, 4)
        XCTAssertEqual(done["d"] as? Bool, true)
    }
    /// r37 #2/#3: a transfer or release names the round it was confirmed in, and a refusal (the
    /// round moved on, the part moved) comes back as false rather than being taken as done.
    /// PostgREST answers every `raise exception` with a 400. Too many new houses this hour is "not
    /// yet", so the queued house has to survive it; too many houses altogether is a refusal.
    func testAnHourlyLimitKeepsTheQueuedHouse() async throws {
        func failure(_ status: Int, _ body: String) async -> SupabaseCircles.Failure? {
            CircleHTTP.reset(status: status, body: body)
            do { _ = try await client().create(name: "بيت", memberName: "أ", dedication: nil, maxMembers: 10); return nil }
            catch { return error as? SupabaseCircles.Failure }
        }
        func raised(_ message: String) -> String { #"{"code":"P0001","details":null,"hint":null,"message":"\#(message)"}"# }

        let hourly = await failure(400, raised("creation rate limit"))
        XCTAssertEqual(hourly?.isPermanent, false)
        XCTAssertEqual(hourly?.isHouseLimit, false)
        let full = await failure(400, raised("house limit"))
        XCTAssertEqual(full?.isPermanent, true)
        XCTAssertEqual(full?.isHouseLimit, true)

        XCTAssertEqual(hourly?.isTurnedAway, true, "the house waits; other houses' changes pass it")
    }

    /// A "no" deletes the change (a read part, a new house), so only the database's own word counts.
    /// Any 4xx did: one 402 from a project over its quota deleted a house just made.
    func testOnlyTheDatabaseRefusesForGood() {
        func http(_ status: Int, _ body: String) -> SupabaseCircles.Failure { .http(status, body) }
        for (status, code) in [(400, "P0001"), (400, "22P02"), (400, "23514"), (409, "23503"), (409, "23505")] {
            let failure = http(status, #"{"code":"\#(code)","message":"no"}"#)
            XCTAssertTrue(failure.isPermanent, code)
            XCTAssertFalse(failure.isTurnedAway, code)
        }
        let notItsWord = [http(402, #"{"message":"Payment Required"}"#), http(403, "<html>blocked</html>"), http(404, ""), http(400, ""),
                          http(404, #"{"code":"PGRST202","message":"Could not find the function"}"#),
                          http(400, #"{"code":"PGRST204","message":"Could not find the column"}"#),
                          http(403, #"{"code":"42501","message":"permission denied for function"}"#),
                          http(400, #"{"code":400,"error_code":"validation_failed"}"#)]
        for failure in notItsWord {
            XCTAssertFalse(failure.isPermanent, "\(failure)")
            XCTAssertTrue(failure.isTurnedAway, "\(failure)")
        }
        // Not about any one change: the whole sync waits.
        for failure in [0, 401, 408, 429, 500, 503].map({ http($0, #"{"code":"P0001"}"#) }) + [.authLost, .decoding, .codeNotFound, .notConfigured] {
            XCTAssertFalse(failure.isPermanent, "\(failure)")
            XCTAssertFalse(failure.isTurnedAway, "\(failure)")
        }
        XCTAssertTrue(http(400, #"{"code":"P0001","message":"owner only"}"#).isOwnerOnly)
        XCTAssertFalse(http(400, #"{"code":"P0001","message":"house limit"}"#).isOwnerOnly)
        XCTAssertFalse(http(502, "owner only").isOwnerOnly)
    }

    func testPartChangesCarryTheirRoundAndRefusalsAreReported() async throws {
        CircleHTTP.reset(status: 200, body: "false")
        let remote = client()
        let took = try await remote.takeJuz(circleID: "circle", juz: 4, expected: "mum", khatmah: 2)
        let released = try await remote.releaseJuz(circleID: "circle", juz: 5, khatmah: 2)
        let ticked = try await remote.setJuzDone(circleID: "circle", juz: 30, done: true, khatmah: 2)
        XCTAssertFalse(took)
        XCTAssertFalse(released)
        XCTAssertFalse(ticked, "a refused final tick is not a finish")
        let requests = CircleHTTP.captured()
        XCTAssertEqual(requests.map { $0.url?.path }, ["/rest/v1/rpc/take_juz", "/rest/v1/rpc/release_juz", "/rest/v1/rpc/set_juz_done"])
        let bodies = try requests.map { try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap($0.httpBody)) as? [String: Any]) }
        XCTAssertEqual(bodies.map { $0["expected_khatmah"] as? Int }, [2, 2, 2])
        XCTAssertEqual(bodies[0]["expected"] as? String, "mum")
        CircleHTTP.reset(status: 200, body: "null")
        do { _ = try await remote.setJuzDone(circleID: "circle", juz: 30, done: true, khatmah: 2); XCTFail("an unreadable reply is not an answer") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .decoding) }
    }
}
