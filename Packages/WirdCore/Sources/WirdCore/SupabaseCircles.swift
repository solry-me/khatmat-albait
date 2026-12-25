import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Talks to the Supabase project described in supabase/schema.sql over plain HTTPS
/// (no SDK, so the app stays small). Sign-in is anonymous: the device gets a user id and a
/// refresh token, nothing else.
public actor SupabaseCircles {
    public struct Session: Codable, Sendable {
        public var accessToken: String
        public var refreshToken: String
        public var userID: String
        public var expiresAt: Date
        public init(accessToken: String, refreshToken: String, userID: String, expiresAt: Date) {
            self.accessToken = accessToken; self.refreshToken = refreshToken
            self.userID = userID; self.expiresAt = expiresAt
        }
    }

    /// `authLost`: the server ended this phone's session for good (a refresh token used twice, the user gone). The next
    /// request signs in afresh as a new account.
    public enum Failure: Error, Equatable {
        case http(Int, String), notConfigured, decoding, codeNotFound, authLost

        /// The database refused this for good (a raised refusal, a bad value, a broken rule): retrying
        /// can't help. Only its own word counts, told by its error code. A 4xx can also come from in
        /// front of it (402 when the project is over its quota, a proxy's 403, 404 while the server
        /// rereads its functions), and taken for refusals those threw away read parts and new houses.
        /// The hourly limit on new houses is "not yet"; taken for a refusal, it deleted the house just made.
        public var isPermanent: Bool {
            guard let body = refusal, let state = Self.sqlState(body) else { return false }
            return ["P0", "22", "23"].contains { state.hasPrefix($0) } && !body.contains("creation rate limit")
        }

        /// Answered with a no that isn't the database's last word on this change: keep it, let other
        /// houses' changes pass, and try again.
        public var isTurnedAway: Bool { refusal != nil && !isPermanent }

        /// The body of a 4xx about this request. Expired sessions, timeouts and rate limits are not
        /// about any one change, so they stop the whole sync instead.
        private var refusal: String? {
            guard case .http(let status, let body) = self,
                  (400..<500).contains(status), ![401, 408, 429].contains(status) else { return nil }
            return body
        }

        /// The house has another owner now, so this phone may not change its code or members.
        public var isOwnerOnly: Bool {
            isPermanent && refusal?.contains("owner only") == true
        }

        /// The five-character code of a database error (`{"code":"P0001",…}`); nil when something else
        /// answered (the API's own codes are longer, the sign-in server's are numbers).
        private static func sqlState(_ body: String) -> String? {
            struct Reply: Decodable { let code: String }
            guard let code = (try? JSONDecoder().decode(Reply.self, from: Data(body.utf8)))?.code, code.count == 5 else { return nil }
            return code
        }

        /// Ten wrong codes within the hour: the server looks at no more of them until it has passed.
        public var isJoinLimit: Bool { refusal?.contains("join rate limit") == true }

        /// The server answered that it can't now: too many asked from this address (429), it is overwhelmed or down
        /// (5xx), or the project is over its quota (402). The phone's own connection is fine, and must not be blamed.
        public var isUnavailable: Bool {
            guard case .http(let status, _) = self else { return false }
            return status == 402 || status == 429 || status >= 500
        }

        /// The account already has as many houses of its own as the server allows.
        public var isHouseLimit: Bool {
            guard case .http(400, let body) = self else { return false }
            return body.contains("house limit")
        }
    }

    /// See `Failure.isUnavailable`.
    public static func isUnavailable(_ error: Error) -> Bool { (error as? Failure)?.isUnavailable == true }

    /// The server was reached and is failing, or is too slow to answer; not a phone without a connection.
    public static func serverIsFailing(_ error: Error) -> Bool {
        if let failure = error as? Failure {
            switch failure {
            case .http, .decoding: return true
            case .notConfigured, .codeNotFound, .authLost: return false
            }
        }
        return (error as? URLError)?.code == .timedOut
    }

    private let baseURL: URL
    private let anonKey: String
    private let urlSession: URLSession
    public private(set) var session: Session?
    private var authentication: Task<Session, Error>?
    private var sessionNeedsSave = false
    /// The reading day for which the server wouldn't take the day's end (`reportProgress`).
    private var dayEndsRefusedOn: String?
    /// The houses as last answered, with the server's stamp for them: asked with it, it only says that nothing changed.
    private var known: (stamp: String, circles: [ReadingCircle])?
    /// This server has no `my_circles_since` yet: it's asked for the whole list until the app is opened again.
    private var asksForAll = false
    /// The last refresh ended the session for good (`Failure.authLost`); a new sign-in clears it.
    public private(set) var sessionLost = false
    private let saveSession: @Sendable (Session) throws -> Void

    public init(baseURL: URL, anonKey: String, session: Session?, urlSession: URLSession = .shared,
                saveSession: @escaping @Sendable (Session) throws -> Void) {
        self.baseURL = baseURL
        self.anonKey = anonKey
        self.session = session
        self.urlSession = urlSession
        self.saveSession = saveSession
    }

    // MARK: Auth

    private struct AuthResponse: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        let user: User
        struct User: Decodable { let id: String }
    }

    private func signInAnonymously() async throws -> Session {
        let data = try await send(path: "auth/v1/signup", body: ["data": [String: String]()], auth: false)
        return try store(data)
    }

    private func refresh(_ s: Session) async throws -> Session {
        var attempt = 0
        while true {
            do {
                // A short timeout, so a retry still lands inside the server's reuse window.
                let data = try await send(path: "auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
                                          body: ["refresh_token": s.refreshToken], auth: false, timeout: 10)
                return try store(data)
            } catch is URLError where attempt < 2 {
                // The reply was lost, so the server may already have rotated the token. Asked again within its reuse
                // window it answers with the current one; asked later it revokes the whole session.
                attempt += 1
                try await Task.sleep(nanoseconds: 600_000_000 * UInt64(attempt))
            } catch Failure.http(let status, let body) where [400, 401, 403].contains(status) && Self.endsSession(body) {
                // Revoked for good: forget it, so the next request starts a new account instead of
                // failing as "offline" forever.
                session = nil
                known = nil
                sessionNeedsSave = false
                sessionLost = true
                throw Failure.authLost
            }
        }
    }

    /// The app has forgotten the lost account: the next request may sign in afresh.
    public func startOver() { sessionLost = false }

    /// The auth server's answers that end a session for good.
    static func endsSession(_ body: String) -> Bool {
        ["refresh_token_already_used", "refresh_token_not_found", "session_not_found", "user_not_found",
         "session_expired", "Invalid Refresh Token"].contains { body.contains($0) }
    }

    private func store(_ data: Data) throws -> Session {
        guard let r = try? JSONDecoder().decode(AuthResponse.self, from: data) else { throw Failure.decoding }
        guard !r.user.id.isEmpty, session == nil || session?.userID == r.user.id else { throw Failure.decoding }
        let s = Session(accessToken: r.access_token, refreshToken: r.refresh_token, userID: r.user.id,
                        expiresAt: Date().addingTimeInterval(r.expires_in - 60))
        session = s
        sessionLost = false
        sessionNeedsSave = true
        try saveSession(s)
        sessionNeedsSave = false
        return s
    }

    private func validSession() async throws -> Session {
        // After a lost session nothing signs in on its own: a request would quietly become a new account under the app.
        // The app forgets the old one, then calls `startOver()`.
        if sessionLost { throw Failure.authLost }
        if let s = session, s.expiresAt > Date() {
            if sessionNeedsSave { try saveSession(s); sessionNeedsSave = false }
            return s
        }
        if let authentication { return try await authentication.value }
        let saved = session
        let task = Task { [self] in
            // A failed refresh must preserve the saved identity, even after a reinstall.
            if let saved { return try await refresh(saved) }
            return try await signInAnonymously()
        }
        authentication = task
        defer { authentication = nil }
        return try await task.value
    }

    public func userID() async throws -> String { try await validSession().userID }

    // MARK: Circles

    /// - Parameter today: my wird day; members who haven't reported for it show 0 pages.
    public func myCircles(today: String? = nil) async throws -> [ReadingCircle] {
        if !asksForAll {
            // Another look can end while this one is on its way: «unchanged» is about the stamp this one sent.
            let known = self.known
            do {
                let data = try await rpc("my_circles_since", ["viewer_day": today.map { $0 as Any } ?? NSNull(),
                                                              "known": known.map { $0.stamp as Any } ?? NSNull()])
                let uid = try signedInID()
                guard let answer = try? JSONDecoder().decode(SinceDTO.self, from: data) else { throw Failure.decoding }
                guard let houses = answer.houses else {
                    guard let known, known.stamp == answer.stamp else { throw Failure.decoding }
                    return known.circles
                }
                let circles = try Self.circles(houses, today: today, userID: uid).filter { Self.holds($0, uid) }
                self.known = (answer.stamp, circles)
                return circles
            } catch Failure.http(404, _) {
                // A server not yet migrated only knows the whole list.
                asksForAll = true
            }
        }
        let data = try await rpc("my_circles", ["viewer_day": today.map { $0 as Any } ?? NSNull()])
        if String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) == "null" { return [] }
        let uid = try signedInID()
        return try Self.decodeCircles(data, today: today, userID: uid).filter { Self.holds($0, uid) }
    }

    private func signedInID() throws -> String {
        guard let uid = session?.userID, !uid.isEmpty else { throw Failure.decoding }
        return uid
    }

    private static func holds(_ circle: ReadingCircle, _ uid: String) -> Bool { circle.members.contains { $0.id == uid } }

    private func updateMembership(circleID: String, fields: [String: Any]) async throws {
        let uid = try await userID()
        _ = try await send(path: "rest/v1/circle_members", method: "PATCH",
                           query: [URLQueryItem(name: "user_id", value: "eq.\(uid)"),
                                   URLQueryItem(name: "circle_id", value: "eq.\(circleID)")],
                           body: fields)
    }

    public func updateMe(circleID: String, avatar: String?) async throws {
        try await updateMembership(circleID: circleID, fields: ["avatar": avatar.map { $0 as Any } ?? NSNull()])
    }

    private static func circleID(_ data: Data) throws -> String {
        guard let id = try? JSONDecoder().decode(UUID.self, from: data) else { throw Failure.decoding }
        return id.uuidString.lowercased() // match the UUID strings in my_circles
    }

    @discardableResult
    public func create(name: String, memberName: String, code: String = "", dedication: String?, maxMembers: Int, requestID: String = UUID().uuidString) async throws -> String {
        var args: [String: Any] = ["circle_name": name, "member_name": memberName, "invite_code": code, "max_members": maxMembers, "request_id": requestID]
        if let dedication { args["dedication"] = dedication }
        let data = try await rpc("create_circle", args)
        return try Self.circleID(data)
    }

    public func join(code: String, memberName: String) async throws -> String {
        let data = try await rpc("join_circle", ["invite_code": code.uppercased().filter { !$0.isWhitespace && $0 != "-" }, "member_name": memberName])
        if String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) == "null" {
            throw Failure.codeNotFound
        }
        return try Self.circleID(data)
    }

    /// - Returns: false when the server refused the tick: the round moved on, or the part is no
    ///   longer this member's. The caller must not treat a refused final tick as a finish.
    @discardableResult
    public func setJuzDone(circleID: String, juz: Int, done: Bool, khatmah: Int) async throws -> Bool {
        let data = try await rpc("set_juz_done", ["c": circleID, "j": juz, "d": done, "expected_khatmah": khatmah])
        return try Self.decodeBool(data)
    }

    /// A part read to its end whose tick was refused, because the house shared its parts out again while the tick
    /// waited (someone joined or left). It was read, so it's taken from whoever holds it now and ticked. Returns false
    /// when the round moved on or a relative has read it too.
    public func reclaimJuz(circleID: String, juz: Int, khatmah: Int) async throws -> Bool {
        let me = try await userID()
        // The parts can be shared out once more between two of these requests: then it looks again.
        for _ in 0..<3 {
            guard let house = try await myCircles().first(where: { $0.id == circleID }), house.khatmahsCompleted == khatmah,
                  let slot = house.khatmah.first(where: { $0.juz == juz }), !slot.done else { return false }
            if slot.memberID != me {
                guard try await takeJuz(circleID: circleID, juz: juz, expected: slot.memberID, khatmah: khatmah) else { continue }
            }
            if try await setJuzDone(circleID: circleID, juz: juz, done: true, khatmah: khatmah) { return true }
        }
        return false
    }

    /// Takes a part from the holder the reader saw (nil: a free part), only in the round the
    /// reader confirmed it for. Returns false when either has changed.
    @discardableResult
    public func takeJuz(circleID: String, juz: Int, expected: String?, khatmah: Int?) async throws -> Bool {
        let data = try await rpc("take_juz", ["c": circleID, "j": juz, "expected": expected.map { $0 as Any } ?? NSNull(),
                                              "expected_khatmah": khatmah.map { $0 as Any } ?? NSNull()])
        return try Self.decodeBool(data)
    }

    /// Takes whatever holds the part now. Kept for tests and tools; the app names holder and round.
    public func takeJuz(circleID: String, juz: Int) async throws {
        _ = try await rpc("take_juz", ["c": circleID, "j": juz])
    }

    public func removeMember(circleID: String, memberID: String) async throws {
        _ = try await rpc("remove_member", ["c": circleID, "member": memberID])
    }

    public func rotateCode(circleID: String) async throws {
        _ = try await rpc("rotate_code", ["c": circleID])
    }

    public func upgradeOwnedCircles() async throws {
        _ = try await rpc("upgrade_owned_circles", [:])
    }

    /// Gives a part back, only in the round the reader confirmed it for. Returns false when the
    /// round has moved on or the part is no longer this member's to give.
    @discardableResult
    public func releaseJuz(circleID: String, juz: Int, khatmah: Int?) async throws -> Bool {
        let data = try await rpc("release_juz", ["c": circleID, "j": juz, "expected_khatmah": khatmah.map { $0 as Any } ?? NSNull()])
        return try Self.decodeBool(data)
    }

    public func leave(circleID: String) async throws {
        _ = try await rpc("leave_circle", ["c": circleID])
    }

    /// Deletes this account on the server (every house left, the anonymous user removed) and
    /// forgets the session, so a later house signs in afresh.
    public func deleteAccount() async throws {
        _ = try await rpc("delete_my_account", [:])
        session = nil
        known = nil
    }

    /// Deletes the account this phone saved, without ever creating one, and returns its id.
    /// nil means this phone never had an account, so nothing of it is on the server.
    /// The app's own idea of "my id" can lag behind: a first join that fails still signs up and
    /// saves a session, so only the saved session can say whether an account exists.
    public func deleteExistingAccount() async throws -> String? {
        // A sign-up or refresh already in flight decides which account is the saved one.
        if let authentication { _ = try? await authentication.value }
        // A lost session isn't "never had an account": the server still holds it.
        if sessionLost { throw Failure.authLost }
        guard let saved = session else { return nil }
        // An empty id is the app's stand-in for credentials it could not read (a locked
        // Keychain). That is not "no account", so refuse rather than report success.
        guard !saved.userID.isEmpty else { throw Failure.decoding }
        try await deleteAccount()
        sessionNeedsSave = false
        return saved.userID
    }

    /// - Parameter dayEnds: when this reading day ends here (`WirdClock.sharedEnd`), so relatives whose
    ///   date is already another still see it until then.
    public func reportProgress(circleID: String, day: String, pages: Int, target: Int, streak: Int, dayEnds: Date? = nil) async throws {
        let report: [String: Any] = ["day": day, "today_pages": pages, "today_target": target]
        guard let dayEnds, dayEndsRefusedOn != day else { return try await updateMembership(circleID: circleID, fields: report) }
        var full = report
        full["day_ends"] = dayEnds.formatted(.iso8601)
        do { try await updateMembership(circleID: circleID, fields: full) }
        catch Failure.http(let status, _) where [400, 403, 404].contains(status) {
            // A server not yet migrated refuses the whole report for the column it doesn't know, so
            // the report goes without it. Offered again the next day: a phone that never closes the
            // app then finds out by itself.
            try await updateMembership(circleID: circleID, fields: report)
            dayEndsRefusedOn = day
        }
    }

    // MARK: Decoding

    private static func decodeBool(_ data: Data) throws -> Bool {
        guard let value = try? JSONDecoder().decode(Bool.self, from: data) else { throw Failure.decoding }
        return value
    }

    private struct CircleDTO: Decodable {
        let id: String
        let name: String
        let dedication: String?
        let code: String
        let created_by: String?
        let my_member_id: String?
        let khatmahs_completed: Int
        /// In seconds since 1970.
        let finished_at: Double?
        let members: [MemberDTO]?
        let juz: [JuzDTO]?
        /// The same in one line, from `my_circles_since` (`slots`).
        let parts: String?
    }
    private struct SinceDTO: Decodable { let stamp: String; let houses: [CircleDTO]? }
    private struct MemberDTO: Decodable {
        let id: String; let name: String; let day: String? // Older responses only.
        let today_pages: Int; let today_target: Int
        let avatar: String?
        let joined_since: Bool?
        /// "7 8 9 22".
        let finished_parts: String?
    }
    private struct JuzDTO: Decodable { let juz: Int; let user_id: String?; let done: Bool }

    /// - Parameter today: members whose `day` isn't today show 0 pages (they haven't opened the app yet).
    public static func decodeCircles(_ data: Data, today: String? = nil, userID: String? = nil) throws -> [ReadingCircle] {
        guard let dtos = try? JSONDecoder().decode([CircleDTO].self, from: data) else { throw Failure.decoding }
        return try circles(dtos, today: today, userID: userID)
    }

    /// The thirty parts in order: the holder's place in `members` from 0, «-» for no one, then «+» once read ("0+ 0 - 1").
    private static func slots(_ parts: String, _ members: [CircleMember]) throws -> [JuzSlot] {
        try parts.split(separator: " ").enumerated().map { i, part in
            let done = part.hasSuffix("+"), holder = done ? part.dropLast() : part
            if holder == "-" { return JuzSlot(juz: i + 1, memberID: nil, done: done) }
            guard let place = Int(holder), members.indices.contains(place) else { throw Failure.decoding }
            return JuzSlot(juz: i + 1, memberID: members[place].id, done: done)
        }
    }

    private static func circles(_ dtos: [CircleDTO], today: String?, userID: String?) throws -> [ReadingCircle] {
        try dtos.map { c in
            // Use our local identity for self comparisons. Other IDs stay house-specific.
            func localID(_ id: String) -> String {
                id == c.my_member_id ? (userID ?? id) : id
            }
            let members = (c.members ?? []).map { m in
                let current = m.day == nil || today == nil || m.day == today
                return CircleMember(id: localID(m.id), name: m.name, todayPages: current && m.today_target > 0 ? m.today_pages : 0,
                                    todayTarget: current ? m.today_target : 0, streak: 0, avatar: m.avatar,
                                    joinedSince: m.joined_since,
                                    finishedParts: m.finished_parts.map { $0.split(separator: " ").compactMap { Int($0) } })
            }
            var circle = ReadingCircle(id: c.id, name: c.name, code: c.code, members: members,
                                       khatmah: try c.parts.map { try slots($0, members) }
                                           ?? (c.juz ?? []).map { JuzSlot(juz: $0.juz, memberID: $0.user_id.map(localID), done: $0.done) },
                                       khatmahsCompleted: c.khatmahs_completed)
            circle.finishedAt = c.finished_at.map(Date.init(timeIntervalSince1970:))
            circle.dedication = c.dedication
            circle.ownerID = c.created_by.map(localID)
            return circle
        }
    }

    // MARK: HTTP

    private func rpc(_ name: String, _ args: [String: Any]) async throws -> Data {
        try await send(path: "rest/v1/rpc/\(name)", body: args)
    }

    /// iOS waits a minute for each, and joining a house asks three times in a row with its button spinning. These
    /// are small answers: twenty seconds of silence is a line that isn't there.
    private func send(path: String, method: String = "POST", query: [URLQueryItem] = [], body: Any? = nil, auth: Bool = true,
                      timeout: TimeInterval = 20, retried: Bool = false) async throws -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let token = auth ? try await validSession().accessToken : anonKey
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
        // Leaving a house can cancel a write while it waits for authentication.
        try Task.checkCancellation()
        let (data, response) = try await urlSession.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        // A token the phone still thinks valid was refused (the clock moved back, the server ended it early): refresh
        // once and try again, rather than "offline" until it expires here.
        if status == 401, auth, !retried, session != nil {
            session?.expiresAt = .distantPast
            return try await send(path: path, method: method, query: query, body: body, auth: auth, timeout: timeout, retried: true)
        }
        guard (200..<300).contains(status) else { throw Failure.http(status, String(decoding: data, as: UTF8.self)) }
        return data
    }
}
