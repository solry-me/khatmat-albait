import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import WirdCore

/// Answers requests from a queue: a status and body, or a dropped connection.
private final class QueuedHTTP: URLProtocol {
    enum Reply { case http(Int, String), dropped }
    static let lock = NSLock()
    static var replies: [Reply] = []
    static var paths: [String] = []

    static func reset(_ queue: [Reply]) { lock.lock(); replies = queue; paths = []; lock.unlock() }
    static func seen() -> [String] { lock.lock(); defer { lock.unlock() }; return paths }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.lock()
        Self.paths.append(request.url?.path ?? "")
        let reply = Self.replies.isEmpty ? .http(503, "empty") : Self.replies.removeFirst()
        Self.lock.unlock()
        switch reply {
        case .dropped:
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
        case let .http(status, body):
            let http = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }
    override func stopLoading() {}
}

/// r43 #2 and #9: a session the server ended, a refresh reply lost on the way, a 401 on a token
/// the phone still thought valid.
final class SessionRecoveryTests: XCTestCase {
    private let token = #"{"access_token":"a2","refresh_token":"r2","expires_in":3600,"user":{"id":"same-user"}}"#

    private func client(expired: Bool) -> SupabaseCircles {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [QueuedHTTP.self]
        let session = SupabaseCircles.Session(accessToken: "a1", refreshToken: "r1", userID: "same-user",
                                              expiresAt: expired ? .distantPast : .distantFuture)
        return SupabaseCircles(baseURL: URL(string: "https://circles.invalid")!, anonKey: "anon",
                               session: session, urlSession: URLSession(configuration: config)) { _ in }
    }

    func testRevokedRefreshEndsTheSessionAndANewOneCanStart() async throws {
        QueuedHTTP.reset([
            .http(400, #"{"code":400,"error_code":"refresh_token_already_used","msg":"Invalid Refresh Token: Already Used"}"#),
            .http(200, #"{"access_token":"n1","refresh_token":"n2","expires_in":3600,"user":{"id":"new-user"}}"#)
        ])
        let remote = client(expired: true)
        do { _ = try await remote.userID(); XCTFail("expected authLost") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .authLost) }
        let lost = await remote.sessionLost
        let gone = await remote.session
        XCTAssertTrue(lost)
        XCTAssertNil(gone)
        // Nothing signs in on its own while the app hasn't forgotten the old account (r44 #1).
        do { _ = try await remote.myCircles(); XCTFail("expected authLost") }
        catch { XCTAssertEqual(error as? SupabaseCircles.Failure, .authLost) }
        XCTAssertEqual(QueuedHTTP.seen(), ["/auth/v1/token"])
        await remote.startOver()
        let user = try await remote.userID()
        XCTAssertEqual(user, "new-user")
        XCTAssertEqual(QueuedHTTP.seen(), ["/auth/v1/token", "/auth/v1/signup"])
        let recovered = await remote.sessionLost
        XCTAssertFalse(recovered)
    }

    func testLostRefreshReplyIsAskedAgain() async throws {
        QueuedHTTP.reset([.dropped, .http(200, token)])
        let remote = client(expired: true)
        let user = try await remote.userID()
        XCTAssertEqual(user, "same-user")
        XCTAssertEqual(QueuedHTTP.seen(), ["/auth/v1/token", "/auth/v1/token"])
    }

    func testOtherRefreshErrorsKeepTheSession() async throws {
        QueuedHTTP.reset([.http(500, "down")])
        let remote = client(expired: true)
        do { _ = try await remote.userID(); XCTFail("expected a failure") }
        catch { XCTAssertNotEqual(error as? SupabaseCircles.Failure, .authLost) }
        let kept = await remote.session
        XCTAssertEqual(kept?.userID, "same-user")
    }

    func testRefusedTokenRefreshesOnceAndRetries() async throws {
        QueuedHTTP.reset([.http(401, "jwt expired"), .http(200, token), .http(200, #"{"stamp":"a","houses":[]}"#)])
        let remote = client(expired: false)
        let circles = try await remote.myCircles()
        XCTAssertTrue(circles.isEmpty)
        XCTAssertEqual(QueuedHTTP.seen(), ["/rest/v1/rpc/my_circles_since", "/auth/v1/token", "/rest/v1/rpc/my_circles_since"])
    }

    func testEndsSessionReadsTheAuthErrors() {
        XCTAssertTrue(SupabaseCircles.endsSession(#"{"error_code":"session_not_found"}"#))
        XCTAssertFalse(SupabaseCircles.endsSession(#"{"error_code":"over_request_rate_limit"}"#))
    }
}
