import Foundation
import Observation
import Security
import WirdCore

/// The family's house, cached locally with a durable outbox for unfinished sync.
@MainActor
@Observable
final class CircleService {
    var circles: [ReadingCircle] = []
    var lastError: String?
    private let storage: Storage
    private let demo: Bool
    private let remote: SupabaseCircles?
    private var today: String?
    private(set) var myID: String
    @ObservationIgnored private var syncing: Task<Void, Never>?
    @ObservationIgnored private var pending: [Action] = []
    @ObservationIgnored private var desiredReport: Report?
    @ObservationIgnored private var lastReported: Report?

    private struct Report: Codable, Equatable {
        var day: String; var pages: Int; var target: Int
    }
    private struct Action: Codable, Identifiable {
        var id = UUID().uuidString
        var kind: String
        var circleID: String
        var juz: Int? = nil
        var done: Bool? = nil
        var round: Int? = nil
        var expected: String? = nil
        var name: String? = nil
        var memberName: String? = nil
        var avatar: String? = nil
        var dedication: String? = nil
        var limit: Int? = nil
    }

    var isRemote: Bool { remote != nil }

    init(storage: Storage, demo: Bool) {
        self.storage = storage
        self.demo = demo
        if demo {
            myID = "me"
            remote = nil
        } else if FeatureFlags.remoteCircles, let url = URL(string: Config.supabaseURL) {
            let legacy = storage.load(SupabaseCircles.Session.self, from: "supabase-session")
            var saved: SupabaseCircles.Session?
            do {
                let keychain = try CircleSessionKeychain.load()
                if keychain == nil && legacy == nil && FileManager.default.fileExists(atPath: storage.directory.appendingPathComponent("supabase-session.json").path) {
                    throw SupabaseCircles.Failure.decoding
                }
                saved = keychain ?? legacy
                if let legacy {
                    try CircleSessionKeychain.save(saved ?? legacy)
                    try? FileManager.default.removeItem(at: storage.directory.appendingPathComponent("supabase-session.json"))
                }
            } catch {
                // A locked/unavailable Keychain must never turn into a fresh anonymous account.
                saved = legacy ?? SupabaseCircles.Session(accessToken: "", refreshToken: "", userID: "", expiresAt: .distantPast)
            }
            myID = saved?.userID ?? ""
            remote = SupabaseCircles(baseURL: url, anonKey: Config.supabaseAnonKey, session: saved) { session in
                try CircleSessionKeychain.save(session)
            }
        } else {
            let id = UserDefaults.standard.string(forKey: "memberID") ?? UUID().uuidString
            UserDefaults.standard.set(id, forKey: "memberID")
            myID = id
            remote = nil
        }
        if !demo {
            circles = storage.load([ReadingCircle].self, from: "circles") ?? []
            pending = storage.load([Action].self, from: "circle-outbox") ?? []
        }
    }

    var primary: ReadingCircle? { circles.first }
    static func memberLimit(premium: Bool) -> Int { premium ? 30 : 5 }
    static func circleLimit(premium: Bool) -> Int { premium ? 10 : 1 }

    /// One sync at a time: flush the outbox, fetch, then overlay anything still unsent.
    func refresh() async {
        if let syncing { await syncing.value; return }
        guard let remote, !circles.isEmpty || !myID.isEmpty || !pending.isEmpty else { return }
        let task = Task { await synchronize(remote) }
        syncing = task
        await task.value
        syncing = nil
    }

    private func synchronize(_ remote: SupabaseCircles) async {
        var failed = false
        var contested: [Action] = []
        do {
            myID = try await remote.userID()
            while let action = pending.first {
                switch action.kind {
                case "create":
                    let id = try await remote.create(name: action.name!, memberName: action.memberName!, dedication: action.dedication,
                                                     maxMembers: action.limit ?? 5, requestID: action.id)
                    for i in pending.indices where pending[i].circleID == action.circleID { pending[i].circleID = id }
                    if let i = circles.firstIndex(where: { $0.id == action.circleID }) {
                        circles[i] = ReadingCircle(id: id, name: action.name!, code: "", members: [], khatmah: [])
                    }
                    // Avatar failure is cosmetic; do not duplicate the creation or block the outbox.
                    if let avatar = action.avatar { try? await remote.updateMe(avatar: avatar) }
                case "set":
                    try await remote.setJuzDone(circleID: action.circleID, juz: action.juz!, done: action.done!, khatmah: action.round!)
                case "take":
                    let applied = try await remote.takeJuz(circleID: action.circleID, juz: action.juz!, expected: action.expected)
                    if !applied { contested.append(action) }
                case "release": try await remote.releaseJuz(circleID: action.circleID, juz: action.juz!)
                case "leave": try await remote.leave(circleID: action.circleID)
                case "upgrade": try await remote.upgradeOwnedCircles()
                default: break
                }
                pending.removeAll { $0.id == action.id }
                save()
            }
        } catch { failed = true }
        if let report = desiredReport, report != lastReported, !myID.isEmpty {
            do {
                try await remote.reportProgress(day: report.day, pages: report.pages, target: report.target, streak: 0)
                lastReported = report // only a successful response suppresses a retry
            } catch { failed = true }
        }
        do {
            let fetched = try await remote.myCircles(today: today)
            let provisional = circles.filter { circle in pending.contains { $0.kind == "create" && $0.circleID == circle.id } }
            circles = fetched + provisional
            for action in pending { apply(action) }
            applyReport()
            save()
        } catch { failed = true }
        let changedOwner = contested.contains { action in
            guard let slot = circles.first(where: { $0.id == action.circleID })?.khatmah.first(where: { $0.juz == action.juz }) else { return false }
            return slot.memberID != myID
        }
        lastError = failed ? Copy.Circle.offline : (changedOwner ? Copy.Circle.takenElsewhere : nil)
    }

    private func enqueue(_ action: Action) {
        if remote != nil { pending.append(action) }
        apply(action)
        save()
        if remote != nil { Task { await refresh() } }
    }

    private func apply(_ action: Action) {
        if action.kind == "leave" { circles.removeAll { $0.id == action.circleID }; return }
        guard let c = circles.firstIndex(where: { $0.id == action.circleID }),
              let juz = action.juz, let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }) else { return }
        switch action.kind {
        case "set":
            guard circles[c].khatmahsCompleted == action.round, circles[c].khatmah[j].memberID == myID else { return }
            circles[c].khatmah[j].done = action.done ?? false
            if circles[c].khatmah.count == 30 && circles[c].khatmah.allSatisfy(\.done) {
                circles[c].khatmahsCompleted += 1
                for i in circles[c].khatmah.indices { circles[c].khatmah[i].done = false }
            }
        case "take":
            if !circles[c].khatmah[j].done && (circles[c].khatmah[j].memberID == action.expected || circles[c].khatmah[j].memberID == myID) {
                circles[c].khatmah[j].memberID = myID
            }
        case "release": circles[c].khatmah[j].memberID = nil
        default: break
        }
    }

    func create(name: String, myName: String, avatar: String? = nil, dedication: String? = nil, premium: Bool = false) {
        let id = UUID().uuidString
        let me = CircleMember(id: myID, name: myName, todayPages: 0, todayTarget: 0, streak: 0, avatar: avatar)
        var circle = ReadingCircle(id: id, name: name, code: remote == nil ? KhatmahSplit.makeCode() : "", members: [me],
                                   khatmah: KhatmahSplit.assign(memberIDs: [myID]), dedication: dedication)
        circle.ownerID = myID
        circles.append(circle)
        enqueue(Action(kind: "create", circleID: id, name: name, memberName: myName, avatar: avatar,
                       dedication: dedication, limit: Self.memberLimit(premium: premium)))
        Analytics.track(.circleCreated)
    }

    func join(code: String, myName: String, avatar: String?) async -> Bool {
        guard let remote else { lastError = Copy.Circle.joinSoon; return false }
        do {
            try await remote.join(code: code.trimmingCharacters(in: .whitespacesAndNewlines), memberName: myName)
            myID = try await remote.userID()
            if let avatar { try? await remote.updateMe(avatar: avatar) }
            lastReported = nil
            await refresh()
            Analytics.track(.circleJoined)
            return true
        } catch SupabaseCircles.Failure.codeNotFound {
            lastError = Copy.Circle.joinFailed
        } catch { lastError = Copy.Circle.connectionFailed }
        return false
    }

    func setJuzDone(_ juz: Int, in circleID: String, done: Bool) {
        guard let circle = circles.first(where: { $0.id == circleID }),
              let slot = circle.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, slot.done != done else { return }
        enqueue(Action(kind: "set", circleID: circleID, juz: juz, done: done, round: circle.khatmahsCompleted))
    }

    func toggleJuz(_ juz: Int, in circleID: String) {
        guard let slot = circles.first(where: { $0.id == circleID })?.khatmah.first(where: { $0.juz == juz }) else { return }
        setJuzDone(juz, in: circleID, done: !slot.done)
    }

    /// Called before personal completion clears the verse set. Only the juz just read is considered.
    func completeReadJuz(page: Int, quran: Quran, readVerses: Set<VerseRef>) {
        // A boundary page can belong to two juz; check both when that page is marked.
        let candidates = Set(circles.flatMap { $0.khatmah }.filter { $0.memberID == myID && !$0.done }.map(\.juz))
        for juz in candidates.sorted() where quran.pages(inJuz: juz).contains(page) {
            guard quran.pages(inJuz: juz).allSatisfy({ p in quran.verses(onPage: p).allSatisfy(readVerses.contains) }) else { continue }
            for circle in circles { setJuzDone(juz, in: circle.id, done: true) }
        }
    }

    func takeJuz(_ juz: Int, in circleID: String) {
        guard let slot = circles.first(where: { $0.id == circleID })?.khatmah.first(where: { $0.juz == juz }), !slot.done else { return }
        enqueue(Action(kind: "take", circleID: circleID, juz: juz, expected: slot.memberID))
    }

    func releaseJuz(_ juz: Int, in circleID: String) {
        guard let slot = circles.first(where: { $0.id == circleID })?.khatmah.first(where: { $0.juz == juz }),
              slot.memberID == myID, !slot.done else { return }
        enqueue(Action(kind: "release", circleID: circleID, juz: juz))
    }

    func nextJuz(in circle: ReadingCircle) -> JuzSlot? { circle.khatmah.first { $0.memberID == myID && !$0.done } }

    func redistribute(_ circleID: String) {
        guard remote == nil, let c = circles.firstIndex(where: { $0.id == circleID }) else { return }
        circles[c].khatmah = KhatmahSplit.assign(memberIDs: circles[c].members.map(\.id))
        save()
    }

    func reportProgress(day: DayKey, pages: Int, target: Int, streak: Int) {
        today = day.description
        desiredReport = Report(day: day.description, pages: pages, target: target)
        // Yesterday's totals must never appear as today's before the first server refresh.
        if storage.load(String.self, from: "circle-report-day") != today {
            for c in circles.indices { for m in circles[c].members.indices { circles[c].members[m].todayPages = 0 } }
        }
        if !demo { storage.save(day.description, as: "circle-report-day") }
        applyReport()
        save()
        guard remote != nil, !circles.isEmpty || !myID.isEmpty else { return }
        Task { await refresh() }
    }

    private func applyReport() {
        guard let report = desiredReport else { return }
        for c in circles.indices {
            if let m = circles[c].members.firstIndex(where: { $0.id == myID }) {
                circles[c].members[m].todayPages = report.pages
                circles[c].members[m].todayTarget = report.target
            }
        }
    }

    func leave(_ circleID: String) { enqueue(Action(kind: "leave", circleID: circleID)) }
    func upgradeOwnedCircles() {
        guard remote != nil, !myID.isEmpty || !pending.isEmpty else { return }
        if !pending.contains(where: { $0.kind == "upgrade" }) { enqueue(Action(kind: "upgrade", circleID: "")) }
    }

    func removeMember(_ memberID: String, from circleID: String) async {
        guard let remote else {
            if let c = circles.firstIndex(where: { $0.id == circleID }) {
                circles[c].members.removeAll { $0.id == memberID }
                redistribute(circleID)
            }
            return
        }
        do { try await remote.removeMember(circleID: circleID, memberID: memberID); await refresh() }
        catch { lastError = Copy.Circle.connectionFailed }
    }

    func rotateCode(_ circleID: String) async {
        guard let remote else {
            if let c = circles.firstIndex(where: { $0.id == circleID }) { circles[c].code = KhatmahSplit.makeCode(); save() }
            return
        }
        do { try await remote.rotateCode(circleID: circleID); await refresh() }
        catch { lastError = Copy.Circle.connectionFailed }
    }

    func inviteURL(for circle: ReadingCircle) -> URL { URL(string: "\(Config.inviteScheme)://join/\(circle.code)")! }
    private func save() {
        guard !demo else { return }
        storage.save(circles, as: "circles")
        storage.save(pending, as: "circle-outbox")
    }
}

/// AfterFirstUnlockThisDeviceOnly keeps anonymous membership across reinstall on this device.
private enum CircleSessionKeychain {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.khatmatalbait.circles",
         kSecAttrAccount as String: "anonymous-session"]
    }
    static func load() throws -> SupabaseCircles.Session? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        return try JSONDecoder().decode(SupabaseCircles.Session.self, from: data)
    }
    static func save(_ session: SupabaseCircles.Session) throws {
        let attributes: [String: Any] = [kSecValueData as String: try JSONEncoder().encode(session),
                                        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
