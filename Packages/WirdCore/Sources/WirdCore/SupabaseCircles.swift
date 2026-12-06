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
    }

    public enum Failure: Error, Equatable { case http(Int, String), notConfigured, decoding }

    private let baseURL: URL
    private let anonKey: String
    private let urlSession: URLSession
    public private(set) var session: Session?
    private let saveSession: @Sendable (Session) -> Void

    public init(baseURL: URL, anonKey: String, session: Session?, urlSession: URLSession = .shared,
                saveSession: @escaping @Sendable (Session) -> Void) {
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
        let data = try await send(path: "auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
                                  body: ["refresh_token": s.refreshToken], auth: false)
        return try store(data)
    }

    private func store(_ data: Data) throws -> Session {
        guard let r = try? JSONDecoder().decode(AuthResponse.self, from: data) else { throw Failure.decoding }
        let s = Session(accessToken: r.access_token, refreshToken: r.refresh_token, userID: r.user.id,
                        expiresAt: Date().addingTimeInterval(r.expires_in - 60))
        session = s
        saveSession(s)
        return s
    }

    private func validSession() async throws -> Session {
        if let s = session {
            if s.expiresAt > Date() { return s }
            if let r = try? await refresh(s) { return r }
        }
        return try await signInAnonymously()
    }

    public func userID() async throws -> String { try await validSession().userID }

    // MARK: Circles

    /// - Parameter today: my wird day; members who haven't reported for it show 0 pages.
    public func myCircles(today: String? = nil) async throws -> [ReadingCircle] {
        let data = try await rpc("my_circles", [:])
        if String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) == "null" { return [] }
        return try Self.decodeCircles(data, today: today)
    }

    /// Sets my illustrated avatar in every circle I'm in (RLS only allows my own rows).
    public func updateMe(avatar: String?) async throws {
        let uid = try await userID()
        _ = try await send(path: "rest/v1/circle_members", method: "PATCH",
                           query: [URLQueryItem(name: "user_id", value: "eq.\(uid)")],
                           body: ["avatar": avatar.map { $0 as Any } ?? NSNull()])
    }

    @discardableResult
    public func create(name: String, memberName: String, code: String, dedication: String?, maxMembers: Int) async throws -> String {
        var args: [String: Any] = ["circle_name": name, "member_name": memberName, "invite_code": code, "max_members": maxMembers]
        if let dedication { args["dedication"] = dedication }
        let data = try await rpc("create_circle", args)
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: "\" \n"))
    }

    public func join(code: String, memberName: String) async throws {
        _ = try await rpc("join_circle", ["invite_code": code.uppercased(), "member_name": memberName])
    }

    public func toggleJuz(circleID: String, juz: Int) async throws {
        _ = try await rpc("toggle_juz", ["c": circleID, "j": juz])
    }

    public func takeJuz(circleID: String, juz: Int) async throws {
        _ = try await rpc("take_juz", ["c": circleID, "j": juz])
    }

    public func releaseJuz(circleID: String, juz: Int) async throws {
        _ = try await rpc("release_juz", ["c": circleID, "j": juz])
    }

    public func leave(circleID: String) async throws {
        _ = try await rpc("leave_circle", ["c": circleID])
    }

    /// Updates this user's row in every circle (RLS only allows your own row).
    public func reportProgress(day: String, pages: Int, target: Int, streak: Int) async throws {
        let uid = try await userID()
        _ = try await send(path: "rest/v1/circle_members", method: "PATCH",
                           query: [URLQueryItem(name: "user_id", value: "eq.\(uid)")],
                           body: ["day": day, "today_pages": pages, "today_target": target, "streak": streak,
                                  "updated_at": ISO8601DateFormatter().string(from: Date())])
    }

    // MARK: Decoding

    private struct CircleDTO: Decodable {
        let id: String
        let name: String
        let dedication: String?
        let code: String
        let khatmahs_completed: Int
        let members: [MemberDTO]?
        let juz: [JuzDTO]?
    }
    private struct MemberDTO: Decodable {
        let id: String; let name: String; let day: String
        let today_pages: Int; let today_target: Int; let streak: Int
        let avatar: String?
    }
    private struct JuzDTO: Decodable { let juz: Int; let user_id: String?; let done: Bool }

    /// - Parameter today: members whose `day` isn't today show 0 pages (they haven't opened the app yet).
    public static func decodeCircles(_ data: Data, today: String? = nil) throws -> [ReadingCircle] {
        guard let dtos = try? JSONDecoder().decode([CircleDTO].self, from: data) else { throw Failure.decoding }
        return dtos.map { c in
            let members = (c.members ?? []).map { m in
                let current = today == nil || m.day == today
                return CircleMember(id: m.id, name: m.name, todayPages: current ? m.today_pages : 0,
                                    todayTarget: m.today_target, streak: m.streak, avatar: m.avatar)
            }
            var circle = ReadingCircle(id: c.id, name: c.name, code: c.code, members: members,
                                       khatmah: (c.juz ?? []).map { JuzSlot(juz: $0.juz, memberID: $0.user_id, done: $0.done) },
                                       khatmahsCompleted: c.khatmahs_completed)
            circle.dedication = c.dedication
            return circle
        }
    }

    // MARK: HTTP

    private func rpc(_ name: String, _ args: [String: Any]) async throws -> Data {
        try await send(path: "rest/v1/rpc/\(name)", body: args)
    }

    private func send(path: String, method: String = "POST", query: [URLQueryItem] = [], body: Any? = nil, auth: Bool = true) async throws -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let token = auth ? try await validSession().accessToken : anonKey
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let (data, response) = try await urlSession.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw Failure.http(status, String(decoding: data, as: UTF8.self)) }
        return data
    }
}
