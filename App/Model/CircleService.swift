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
    /// Set when something changed while a sync was running, so it runs once more.
    @ObservationIgnored private var syncAgain = false
    private var pending: [Action] = []
    private(set) var leaveRejected = false
    var leaving: Bool { pending.contains { $0.kind == "leave" } }
    /// House -> account that confirmed joining or creating it on this phone.
    private var sharing: [String: String] = [:]
    @ObservationIgnored private var sending: (circleID: String, task: Task<Void, Error>)?
    /// Verses of each assigned juz read for the family in its current round, keyed
    /// "circle|round|juz". Personal khatmah history never counts toward a family window.
    @ObservationIgnored private var juzLedger: [String: Set<VerseRef>] = [:]
    @ObservationIgnored private var desiredReport: Report?
    @ObservationIgnored private var lastReported: [String: Report] = [:]
    /// True while the account is being deleted. Syncs and joins hold off, so nothing can sign
    /// in again or recreate on the server what the deletion is removing.
    @ObservationIgnored private var deleting = false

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
            // The server already deleted this account, but the phone could not forget its
            // credentials at the time (see deleteMyData). Never resume it; try forgetting again.
            if let deleted = storage.load(String.self, from: "circle-deleted-account"), saved?.userID == deleted {
                saved = nil
                try? CircleSessionKeychain.delete()
                try? FileManager.default.removeItem(at: storage.directory.appendingPathComponent("supabase-session.json"))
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
            if remote != nil {
                if let saved = storage.load([String: String].self, from: "circle-sharing") {
                    sharing = saved
                } else if !myID.isEmpty && !FileManager.default.fileExists(atPath: storage.directory.appendingPathComponent("circle-sharing.json").path) {
                    // Upgrade only previously synced houses. Provisional houses have no code.
                    for circle in circles where !circle.code.isEmpty && circle.members.contains(where: { $0.id == myID }) {
                        sharing[circle.id] = myID
                    }
                }
                for action in pending where action.kind == "leave" { apply(action) }
                storage.save(sharing, as: "circle-sharing")
            }
            juzLedger = storage.load([String: Set<VerseRef>].self, from: "circle-juz-ledger") ?? [:]
        }
    }

    var primary: ReadingCircle? { circles.first }
    static func memberLimit(premium: Bool) -> Int { premium ? 30 : 5 }
    static func circleLimit(premium: Bool) -> Int { premium ? 10 : 1 }

    /// One sync at a time: flush the outbox, fetch, then overlay anything still unsent.
    /// A change made while a sync runs (a juz finished, a page read) gets another pass, since
    /// the running one may already be past its outbox and report steps. At most three passes.
    func refresh() async {
        guard !deleting else { return }
        if let syncing { syncAgain = true; await syncing.value; return }
        guard let remote, !circles.isEmpty || !myID.isEmpty || !pending.isEmpty else { return }
        let task = Task {
            var passes = 0
            repeat {
                syncAgain = false
                passes += 1
                await synchronize(remote)
            } while syncAgain && passes < 3
        }
        syncing = task
        await task.value
        syncing = nil
    }

    /// The server refused this for good (bad input, gone, not allowed): retrying can't help.
    /// Expired sessions, timeouts and rate limits are retried.
    private static func isPermanent(_ status: Int) -> Bool {
        (400..<500).contains(status) && ![401, 408, 429].contains(status)
    }

    private func synchronize(_ remote: SupabaseCircles) async {
        var failed = false
        var rejected = false
        var contested: [Action] = []
        var refusedLeaves: Set<String> = []
        do {
            myID = try await remote.userID()
            var memberships: Set<String>?
            while let action = pending.first(where: { !refusedLeaves.contains($0.id) }) {
                // Queued part completions also disclose reading. A failed lookup must
                // leave the action queued, even when the lookup returned a 4xx.
                if action.kind == "set", memberships == nil {
                    memberships = Set(try await remote.myCircles().map(\.id))
                }
                do {
                    switch action.kind {
                    case "create":
                        let id = try await remote.create(name: action.name!, memberName: action.memberName!, dedication: action.dedication,
                                                         maxMembers: action.limit ?? 5, requestID: action.id)
                        memberships = nil
                        for i in pending.indices where pending[i].circleID == action.circleID { pending[i].circleID = id }
                        // Reading counted before the house reached the server moves to its real id.
                        for key in juzLedger.keys where key.hasPrefix(action.circleID + "|") {
                            juzLedger[id + key.dropFirst(action.circleID.count)] = juzLedger.removeValue(forKey: key)
                        }
                        if let i = circles.firstIndex(where: { $0.id == action.circleID }) {
                            circles[i] = ReadingCircle(id: id, name: action.name!, code: "", members: [], khatmah: [])
                        }
                        // A leave may have arrived while the provisional id was being replaced.
                        if !isLeaving(id) {
                            sharing[id] = myID
                            if let avatar = action.avatar { try? await remote.updateMe(circleID: id, avatar: avatar) }
                        }
                    case "set":
                        if memberships?.contains(action.circleID) == true, sharesProgress(action.circleID) {
                            try await sendProgress(to: action.circleID) {
                                try await remote.setJuzDone(circleID: action.circleID, juz: action.juz!, done: action.done!, khatmah: action.round!)
                            }
                        }
                    case "take":
                        let applied = try await remote.takeJuz(circleID: action.circleID, juz: action.juz!, expected: action.expected)
                        if !applied { contested.append(action) }
                    case "release": try await remote.releaseJuz(circleID: action.circleID, juz: action.juz!)
                    case "leave": try await remote.leave(circleID: action.circleID)
                    case "upgrade": try await remote.upgradeOwnedCircles()
                    default: break
                    }
                } catch SupabaseCircles.Failure.http(let status, _) where Self.isPermanent(status) {
                    // A leave is also the durable exclusion. Keep retrying it without
                    // blocking unrelated houses or spinning on this rejection.
                    if action.kind == "leave" {
                        refusedLeaves.insert(action.id)
                        continue
                    }
                    // Drop it so it can't hold back every later change; a refused creation takes
                    // its provisional house and that house's queued changes with it.
                    if action.kind == "create" {
                        circles.removeAll { $0.id == action.circleID }
                        pending.removeAll { $0.circleID == action.circleID && $0.id != action.id }
                    }
                    rejected = true
                }
                pending.removeAll { $0.id == action.id }
                save()
            }
        } catch { failed = true }
        leaveRejected = !refusedLeaves.isEmpty
        do {
            let previous = Set(sharing.keys)
            let fetched = try await remote.myCircles(today: today)
            // Forget removed memberships, preserving joins that finished during the fetch.
            for id in previous.subtracting(fetched.map(\.id)) {
                sharing[id] = nil
                lastReported[id] = nil
            }
            let provisional = circles.filter { circle in pending.contains { $0.kind == "create" && $0.circleID == circle.id } }
            circles = fetched + provisional
            for action in pending { apply(action) }
            applyReport()
            save()

            // Only this fresh response can confirm membership. Recheck consent after
            // every await, since leave() may run during the fetch or another PATCH.
            for circle in fetched {
                guard !deleting, sharesProgress(circle.id),
                      let report = desiredReport, lastReported[circle.id] != report else { continue }
                do {
                    try await sendProgress(to: circle.id) {
                        try await remote.reportProgress(circleID: circle.id, day: report.day, pages: report.pages,
                                                        target: report.target, streak: 0)
                    }
                    if sharesProgress(circle.id) { lastReported[circle.id] = report }
                } catch { failed = true }
            }
        } catch { failed = true }
        let changedOwner = contested.contains { action in
            guard let slot = circles.first(where: { $0.id == action.circleID })?.khatmah.first(where: { $0.juz == action.juz }) else { return false }
            return slot.memberID != myID
        }
        lastError = failed ? Copy.Circle.offline
            : rejected ? Copy.Circle.rejected
            : (changedOwner ? Copy.Circle.takenElsewhere : nil)
    }

    private func sendProgress(to id: String, _ work: @escaping @MainActor () async throws -> Void) async throws {
        let task = Task { try await work() }
        sending = (id, task)
        defer { sending = nil }
        try await task.value
    }

    private func isLeaving(_ id: String) -> Bool {
        pending.contains { $0.kind == "leave" && $0.circleID == id }
    }

    func sharesProgress(_ id: String) -> Bool {
        remote == nil || (!myID.isEmpty && sharing[id] == myID && !isLeaving(id))
    }

    /// A restored membership or a lost join reply needs explicit consent on this phone.
    func enableSharing(_ id: String) {
        guard !deleting, !isLeaving(id), !myID.isEmpty, circles.contains(where: { $0.id == id }) else { return }
        sharing[id] = myID
        save()
        Task { await refresh() }
    }

    private func enqueue(_ action: Action) {
        if remote != nil { pending.append(action) }
        apply(action)
        save()
        if remote != nil { Task { await refresh() } }
    }

    private func apply(_ action: Action) {
        if action.kind == "leave" {
            sharing[action.circleID] = nil
            lastReported[action.circleID] = nil
            circles.removeAll { $0.id == action.circleID }
            return
        }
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
        // The database's limits (circles.name 60, members.name 40, dedication 80): longer input
        // would be refused for good.
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        let myName = String(myName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        let dedication = dedication.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)) }
            .flatMap { $0.isEmpty ? nil : $0 }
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
        guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
        do {
            let id = try await remote.join(code: code.trimmingCharacters(in: .whitespacesAndNewlines),
                                           memberName: String(myName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)))
            // A deletion that started meanwhile removes this membership; asking for the id now
            // would sign up a fresh account behind it.
            guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
            myID = try await remote.userID()
            guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
            guard !isLeaving(id) else { lastError = Copy.Circle.leaving; return false }
            sharing[id] = myID
            lastReported[id] = nil
            save()
            if let avatar { try? await remote.updateMe(circleID: id, avatar: avatar) }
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

    /// Verses just marked read: each counts toward the juz it belongs to, in every house where
    /// that juz is yours and not yet done this round. When all of a juz's own verses are in,
    /// its window is done. Only reading done while the juz was yours counts.
    func creditRead(_ verses: [VerseRef], quran: Quran) {
        var changed = false
        for circle in circles where circle.code.isEmpty || sharesProgress(circle.id) {
            let round = circle.khatmahsCompleted
            // Forget earlier rounds of this house.
            for key in juzLedger.keys where key.hasPrefix(circle.id + "|") && !key.hasPrefix("\(circle.id)|\(round)|") {
                juzLedger[key] = nil; changed = true
            }
            for slot in circle.khatmah where slot.memberID == myID && !slot.done {
                let mine = verses.filter { quran.juz(of: $0) == slot.juz }
                guard !mine.isEmpty else { continue }
                let key = "\(circle.id)|\(round)|\(slot.juz)"
                juzLedger[key, default: []].formUnion(mine)
                changed = true
                if juzLedger[key]!.count >= Self.verseCount(inJuz: slot.juz, quran: quran) {
                    setJuzDone(slot.juz, in: circle.id, done: true)
                }
            }
        }
        if changed { save() }
    }

    /// A verse unmarked: it no longer counts for the family either.
    func uncreditRead(_ verse: VerseRef) {
        var changed = false
        for key in juzLedger.keys {
            if juzLedger[key]?.remove(verse) != nil { changed = true }
        }
        if changed { save() }
    }

    private static var juzSizes: [Int: Int] = [:]
    private static func verseCount(inJuz juz: Int, quran: Quran) -> Int {
        if let n = juzSizes[juz] { return n }
        let n = quran.pages(inJuz: juz).reduce(0) { total, page in
            total + quran.verses(onPage: page).filter { quran.juz(of: $0) == juz }.count
        }
        juzSizes[juz] = n
        return n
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
        if !demo && storage.load(String.self, from: "circle-report-day") != today {
            for c in circles.indices {
                for m in circles[c].members.indices {
                    circles[c].members[m].todayPages = 0
                    circles[c].members[m].todayTarget = 0
                }
            }
        }
        if !demo { storage.save(day.description, as: "circle-report-day") }
        applyReport()
        save()
        guard remote != nil, !circles.isEmpty || !pending.isEmpty else { return }
        Task { await refresh() }
    }

    private func applyReport() {
        guard let report = desiredReport else { return }
        for c in circles.indices where circles[c].code.isEmpty || sharesProgress(circles[c].id) {
            if let m = circles[c].members.firstIndex(where: { $0.id == myID }) {
                circles[c].members[m].todayPages = report.pages
                circles[c].members[m].todayTarget = report.target
            }
        }
    }

    func leave(_ circleID: String) {
        guard !isLeaving(circleID) else { return }
        if sending?.circleID == circleID { sending?.task.cancel() }
        // Keep a pending create so its idempotent retry can recover the real id for leave.
        pending.removeAll { $0.circleID == circleID && $0.kind != "create" }
        enqueue(Action(kind: "leave", circleID: circleID))
    }

    /// Deletes what this phone put on the server (every house left, the anonymous account
    /// removed) and forgets that account: nothing is sent again until a house is created or
    /// joined. Reading, prayers and settings stay on the phone.
    /// Returns true only once the server confirms the deletion, or when this phone never had an
    /// account. Otherwise it sets `lastError` and keeps everything, so it can be tried again.
    func deleteMyData() async -> Bool {
        guard !deleting else { return false }
        // Set before the first wait, so no sync or join can start while this runs.
        deleting = true
        defer { deleting = false }
        if let syncing { await syncing.value }
        if let remote {
            // Asked of the saved session, not `myID`: a first join that failed has an account
            // on the server while `myID` is still empty.
            let deleted: String?
            do { deleted = try await remote.deleteExistingAccount() }
            catch { lastError = Copy.Settings.deleteFailed; return false }
            // The server confirmed. If the phone refuses to forget the credentials, remember
            // which account was deleted so a relaunch never resumes it.
            let legacy = storage.directory.appendingPathComponent("supabase-session.json")
            do {
                try CircleSessionKeychain.delete()
                if FileManager.default.fileExists(atPath: legacy.path) { try FileManager.default.removeItem(at: legacy) }
            } catch {
                if let deleted { storage.save(deleted, as: "circle-deleted-account") }
            }
            myID = ""
        }
        circles = []
        pending = []
        juzLedger = [:]
        desiredReport = nil
        lastReported = [:]
        sharing = [:]
        leaveRejected = false
        lastError = nil
        save()
        return true
    }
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
        storage.save(pending, as: "circle-outbox")
        if remote != nil { storage.save(sharing, as: "circle-sharing") }
        storage.save(circles, as: "circles")
        storage.save(juzLedger, as: "circle-juz-ledger")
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
    /// Throws unless the item is gone, so a failure is never mistaken for a forgotten account.
    static func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
