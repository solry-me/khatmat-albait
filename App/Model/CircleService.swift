import Foundation
import Observation
import Security
import WirdCore

/// A reader session belongs to one house's assignment, even if a sync starts a new round.
struct FamilyPart: Hashable {
    let circleID: String
    let round: Int
    let juz: Int

    fileprivate var key: String { "\(circleID)|\(round)|\(juz)" }
}

/// What one mark added to one part of one house.
struct FamilyCredit {
    let part: FamilyPart
    let verses: Set<VerseRef>
    /// It was the mark that finished the part.
    let finished: Bool
}

/// The family's house, cached locally with a durable outbox for unfinished sync.
@MainActor
@Observable
final class CircleService {
    var circles: [ReadingCircle] = []
    var lastError: String?
    /// The last «حذف بياناتي» could only clear this phone: the server had ended its session (r44 #2).
    private(set) var deletedOnPhoneOnly = false
    /// The file that remembers an account whose session the server ended.
    private static let lostAccount = "circle-lost-account"
    private let files: CircleFiles
    private let project: String
    private var unavailable = false
    private(set) var writeFailed = false
    private var draftID: String?
    private let demo: Bool
    @ObservationIgnored private var remote: SupabaseCircles?
    /// This run began before the phone's first unlock, so nothing could be read (`restoreAfterUnlock`).
    @ObservationIgnored private var unreadAtLaunch = false
    private var today: String?
    private(set) var myID: String
    @ObservationIgnored private var syncing: Task<Void, Never>?
    /// Set when something changed while a sync was running, so it runs once more.
    @ObservationIgnored private var syncAgain = false
    @ObservationIgnored private var pace = SyncPace()
    @ObservationIgnored private var notice = SyncNotice()
    /// When a reading day ends on this phone, for relatives whose date is already another. The app
    /// answers it (its clock knows Fajr and the city); without it reports go by date alone.
    @ObservationIgnored var dayEnds: (@MainActor (DayKey) -> Date?)?
    private var pending: [Action] = []
    /// The change being sent right now.
    @ObservationIgnored private var sendingID: String?
    private(set) var leaveRejected = false
    var leaving: Bool { pending.contains { $0.kind == "leave" } }
    /// House -> account that confirmed joining or creating it on this phone.
    private var sharing: [String: String] = [:]
    @ObservationIgnored private var sending: (circleID: String, cancel: () -> Void)?
    /// Provisional id -> the id the server gave a house created offline. A part opened in the
    /// reader before the house reached the server keeps naming the provisional id, so the passage
    /// stays put; everything that looks the part up resolves it here (r37 #6).
    private var realIDs: [String: String] = [:]
    /// Verses of each assigned juz read for the family in its current round, keyed
    /// "circle|round|juz". Personal khatmah history never counts toward a family window.
    private var juzLedger: [String: Set<VerseRef>] = [:]
    @ObservationIgnored private var desiredReport: Report?
    @ObservationIgnored private var lastReported: [String: Report] = [:]
    /// True while the account is being deleted. Syncs and joins hold off, so nothing can sign
    /// in again or recreate on the server what the deletion is removing.
    @ObservationIgnored private var deleting = false

    private struct Report: Codable, Equatable {
        var day: String; var pages: Int; var target: Int
        /// Asked for as it's sent, never saved.
        var ends: Date? = nil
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

    private struct Snapshot: Codable {
        var version: Int
        var project: String
        var account: String
        var circles: [ReadingCircle]
        var pending: [Action]
        var sharing: [String: String]
        var ledger: [String: Set<VerseRef>]
        var reportDay: String?

        // Before first sign-in, only local drafts and their own queued edits are valid.
        var draftsOnly: Bool {
            let drafts = Set(pending.filter { $0.kind == "create" }.map(\.circleID))
            return !drafts.isEmpty && sharing.isEmpty && circles.allSatisfy { $0.code.isEmpty && drafts.contains($0.id) }
                && pending.allSatisfy { $0.kind == "upgrade" || drafts.contains($0.circleID) }
        }
    }

    private static var server: URL? { FeatureFlags.remoteCircles ? URL(string: Config.supabaseURL) : nil }

    init(storage: Storage, demo: Bool) {
        files = CircleFiles(storage: storage)
        self.demo = demo
        project = demo ? "demo" : Self.server?.absoluteString ?? "local"
        myID = demo ? "me" : ""
        if !demo { open() }
    }

    /// Reads this phone's account and the houses saved for it.
    private func open() {
        let url = Self.server
        let scope = project
        var saved: CircleSessionKeychain.Credential?
        var failure: Error?
        do {
            try files.prepare()
            if url != nil { saved = try CircleSessionKeychain.restore(files: files, project: scope) }
        } catch {
            failure = error
        }
        if let url {
            myID = saved?.session?.userID ?? ""
            remote = SupabaseCircles(baseURL: url, anonKey: Config.supabaseAnonKey, session: saved?.session) { session in
                try CircleSessionKeychain.save(session, project: scope)
            }
        } else {
            let id = UserDefaults.standard.string(forKey: "memberID") ?? UUID().uuidString
            UserDefaults.standard.set(id, forKey: "memberID")
            myID = id
            remote = nil
        }
        draftID = saved?.draftID
        do {
            if let failure { throw failure }
            try restore()
        } catch {
            unavailable = true
            // Locked files open at the first unlock. An account that reads but makes no sense never will.
            unreadAtLaunch = !(error is SupabaseCircles.Failure || error is DecodingError)
            lastError = Copy.Circle.storageFailed
        }
    }

    /// Opens the houses when this run began before the phone's first unlock and couldn't read them;
    /// does nothing otherwise. The family tab asked to open the app again, and only a force quit did.
    func restoreAfterUnlock() {
        guard unreadAtLaunch else { return }
        unreadAtLaunch = false
        unavailable = false
        lastError = nil
        let reported = desiredReport
        open()
        guard !unavailable else { return }
        // The day may have been reported before or after this call: the houses show it either way, and
        // the sync, which starts once the caller is done, sends whichever came last.
        if let reported { show(reported) }
        Task { await refresh() }
    }

    /// A house file this version can't read: it was a dead end (every action refused, only a
    /// reinstall out, and that wiped the personal record). The server keeps the houses and the
    /// Keychain the account, so it's set aside and the next refresh brings them back; sharing is
    /// asked again by the usual prompt. Only changes still queued are lost (r43 #3).
    private func setAsideUnreadable() {
        try? files.quarantineState()
        lastError = Copy.Circle.unmatched
    }

    private func restore() throws {
        let state: Snapshot
        let stored: Snapshot?
        do { stored = try files.read(Snapshot.self, "state") }
        catch is DecodingError { return setAsideUnreadable() }
        if let saved = stored {
            // Another version's format: set aside, as an undecodable one is (r43 #3).
            guard saved.version == 1 else { return setAsideUnreadable() }
            let matches = myID.isEmpty ? saved.account == draftID && saved.draftsOnly : saved.account == myID
            guard saved.project == project, matches else {
                try files.quarantineState()
                if isRemote { try files.remove("supabase-session") }
                lastError = Copy.Circle.unmatched
                return
            }
            state = saved
        } else {
            // A roster alone can list several accounts. Require a matching sharing
            // record, a personal draft, or the credential migrated with the loose files.
            let houses = try files.read([ReadingCircle].self, "circles") ?? []
            let consent = try files.read([String: String].self, "circle-sharing") ?? [:]
            let actions = try files.read([Action].self, "circle-outbox") ?? []
            let legacy = isRemote ? try files.read(SupabaseCircles.Session.self, "supabase-session") : nil
            let ids = Set(houses.map(\.id))
            let identified = !isRemote || legacy?.userID == myID || consent.values.contains(myID)
                || houses.contains { $0.code.isEmpty && $0.ownerID == myID }
            guard !myID.isEmpty, identified, consent.values.allSatisfy({ $0 == myID }),
                  houses.allSatisfy({ $0.members.contains(where: { $0.id == myID }) }),
                  actions.allSatisfy({ $0.kind == "leave" || $0.kind == "upgrade" || ids.contains($0.circleID) }) else {
                try files.quarantineState()
                if !houses.isEmpty || !actions.isEmpty { lastError = Copy.Circle.unmatched }
                if isRemote { try files.remove("supabase-session") }
                return
            }
            let ledger = try files.read([String: Set<VerseRef>].self, "circle-juz-ledger") ?? [:]
            state = Snapshot(version: 1, project: project, account: myID, circles: houses,
                             pending: actions, sharing: consent,
                             ledger: ledger.filter { ids.contains(String($0.key.prefix { $0 != "|" })) },
                             reportDay: try files.read(String.self, "circle-report-day"))
            try files.write(state, "state")
        }
        for name in CircleFiles.legacyState { try files.remove(name) }
        if isRemote { try files.remove("supabase-session") }
        circles = state.circles
        pending = state.pending
        sharing = state.sharing
        juzLedger = state.ledger
        today = state.reportDay
        for action in pending where action.kind == "leave" { apply(action) }
    }

    var primary: ReadingCircle? { circles.first }
    static func memberLimit(premium: Bool) -> Int { premium ? 30 : 10 }
    static func circleLimit(premium: Bool) -> Int { premium ? 10 : 1 }

    /// The house the family tab shows, chosen in «بيوتي» or by opening a house from elsewhere
    /// (Home's card, the reader). Falls back to the first house when that one is gone.
    private(set) var selectedID: String?
    var current: ReadingCircle? { circles.first { $0.id == selectedID } ?? primary }
    func select(_ id: String) { selectedID = id }

    /// Free has one house, Plus up to ten. Houses already held are never taken away.
    func canAddHouse(premium: Bool) -> Bool { houseCount < Self.circleLimit(premium: premium) }

    /// Every house this phone holds a place in: the roster, drafts not yet on the server, and a
    /// join the server confirmed whose roster hasn't arrived yet (r37 #7). A house being left
    /// no longer counts.
    var houseCount: Int {
        let leaving = Set(pending.filter { $0.kind == "leave" }.map(\.circleID))
        return Set(circles.map(\.id)).union(sharing.keys).subtracting(leaving).count
    }

    /// The id a house goes by now, for an id taken before the server gave it its real one.
    func resolvedID(_ id: String) -> String { realIDs[id] ?? id }

    /// The house a reader part belongs to, even if it was opened under a provisional id.
    func house(for part: FamilyPart) -> ReadingCircle? {
        let id = resolvedID(part.circleID)
        return circles.first { $0.id == id }
    }

    private func resolved(_ part: FamilyPart) -> FamilyPart {
        FamilyPart(circleID: resolvedID(part.circleID), round: part.round, juz: part.juz)
    }

    /// A code for a house this phone is already in: opening it again is not a new house.
    func house(withCode code: String) -> ReadingCircle? {
        let wanted = code.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        guard !wanted.isEmpty else { return nil }
        return circles.first { !$0.code.isEmpty && $0.code.uppercased() == wanted }
    }

    /// One sync at a time: flush the outbox, fetch, then overlay anything still unsent.
    /// A change made while a sync runs (a juz finished, a page read) gets another pass, since
    /// the running one may already be past its outbox and report steps. At most three passes.
    func refresh() async {
        guard !unavailable, !deleting else { return }
        if writeFailed && !save() { return }
        if let syncing { syncAgain = true; await syncing.value; return }
        guard let remote, !circles.isEmpty || !myID.isEmpty || !pending.isEmpty else { return }
        let task = Task {
            var passes = 0
            repeat {
                syncAgain = false
                passes += 1
                await synchronize(remote)
            } while syncAgain && !unavailable && !writeFailed && passes < 3
        }
        syncing = task
        await task.value
        syncing = nil
        // Changed after the last pass had read the outbox, with no pass left to send it: it waited for
        // the next poll or tap, and there may be none.
        if syncAgain && !unavailable && !writeFailed {
            Task {
                try? await Task.sleep(for: .seconds(2))
                if syncAgain { await refresh() }
            }
        }
        if await remote.sessionLost {
            forgetLostAccount()
            await remote.startOver()
        }
    }

    /// The server ended this phone's session for good (r43 #2): its houses can't be reached as
    /// this account any more, and every sync said "offline" forever. The house data is set aside
    /// and the credentials dropped, so the next join starts a new account, and it says why.
    private func forgetLostAccount() {
        // «حذف بياناتي» can't reach that account from here any more, and must not say it did.
        try? files.write(true, Self.lostAccount)
        try? files.quarantineState()
        try? CircleSessionKeychain.delete()
        myID = ""
        draftID = nil
        circles = []
        pending = []
        realIDs = [:]
        juzLedger = [:]
        desiredReport = nil
        lastReported = [:]
        sharing = [:]
        today = nil
        notice.clear()
        lastError = Copy.Circle.connectionLost
        save()
    }

    /// How long the family screen waits before it looks again.
    var pollPause: TimeInterval { pace.pause }

    /// The family screen shows `lastError` now, so a notice in it has begun to be read.
    func noticeSeen() { notice.seen(at: .now) }

    /// Says what happened, long enough to be read whatever the next syncs find.
    private func announce(_ text: String) {
        notice.raise(text)
        lastError = text
    }

    private func synchronize(_ remote: SupabaseCircles) async {
        var failed = false
        var rejected = false
        var houseLimit = false
        var removedFrom: String?
        var contested: [Action] = []
        var refusedLeaves: Set<String> = []
        // Houses with a change the server turned away for now: their later changes wait behind it.
        var waiting: Set<String> = []
        do {
            let account = try await remote.userID()
            guard myID.isEmpty || myID == account else {
                unavailable = true
                lastError = Copy.Circle.storageFailed
                return
            }
            if myID.isEmpty {
                adoptAccount(account)
                guard save() else { return }
            }
            var memberships: Set<String>?
            while let action = pending.first(where: { !refusedLeaves.contains($0.id) && !waiting.contains($0.circleID) }) {
                // Queued part completions also disclose reading. A failed lookup must
                // leave the action queued, even when the lookup returned a 4xx.
                if action.kind == "set", memberships == nil {
                    memberships = Set(try await remote.myCircles().map(\.id))
                }
                sendingID = action.id
                defer { sendingID = nil }
                do {
                    switch action.kind {
                    case "create":
                        // A queued action missing what it needs (written by another version) is
                        // dropped, not unwrapped: a crash here repeated on every open (r43 #7).
                        guard let name = action.name, let memberName = action.memberName else { break }
                        let id = try await remote.create(name: name, memberName: memberName, dedication: action.dedication,
                                                         maxMembers: action.limit ?? Self.memberLimit(premium: false), requestID: action.id)
                        memberships = nil
                        for i in pending.indices where pending[i].circleID == action.circleID { pending[i].circleID = id }
                        // Reading counted before the house reached the server moves to its real id.
                        for key in juzLedger.keys where key.hasPrefix(action.circleID + "|") {
                            juzLedger[id + key.dropFirst(action.circleID.count)] = juzLedger.removeValue(forKey: key)
                        }
                        // The draft keeps its roster and parts under the real id until the server's
                        // arrive: emptying them stranded a part open in the reader (r37 #6).
                        if let i = circles.firstIndex(where: { $0.id == action.circleID }) {
                            let draft = circles[i]
                            var real = ReadingCircle(id: id, name: draft.name, code: "", members: draft.members, khatmah: draft.khatmah,
                                                     khatmahsCompleted: draft.khatmahsCompleted, dedication: draft.dedication)
                            real.ownerID = draft.ownerID
                            circles[i] = real
                        }
                        realIDs[action.circleID] = id
                        if selectedID == action.circleID { selectedID = id }
                        // A leave may have arrived while the provisional id was being replaced.
                        if !isLeaving(id) {
                            sharing[id] = myID
                            // Queued like any change, so a dropped connection here can't lose the face
                            // (it was sent once, its failure ignored). A newer choice already waits.
                            if let avatar = action.avatar, !pending.contains(where: { $0.kind == "avatar" && $0.circleID == id }) {
                                pending.append(Action(kind: "avatar", circleID: id, avatar: avatar))
                            }
                        }
                    case "set":
                        if memberships?.contains(action.circleID) == true, sharesProgress(action.circleID) {
                            guard let juz = action.juz, let done = action.done, let round = action.round else { break }
                            var accepted = try await sendProgress(to: action.circleID) {
                                try await remote.setJuzDone(circleID: action.circleID, juz: juz, done: done, khatmah: round)
                            }
                            // Read, but no longer this reader's: the parts were shared out again while
                            // the tick waited. Not when the reader has since taken it back or let it go.
                            if !accepted, done, sharesProgress(action.circleID),
                               pending.last(where: { $0.circleID == action.circleID && $0.juz == juz })?.id == action.id {
                                accepted = try await sendProgress(to: action.circleID) {
                                    try await remote.reclaimJuz(circleID: action.circleID, juz: juz, khatmah: round)
                                }
                            }
                            // A refused tick (the part moved, the round moved on) never stands here,
                            // even if the fetch below fails: nothing may announce it (r37 #3).
                            if !accepted { contested.append(action); revert(action) }
                        }
                    case "take":
                        guard let juz = action.juz else { break }
                        let applied = try await remote.takeJuz(circleID: action.circleID, juz: juz, expected: action.expected, khatmah: action.round)
                        if !applied { contested.append(action); revert(action) }
                    case "release":
                        guard let juz = action.juz else { break }
                        let applied = try await remote.releaseJuz(circleID: action.circleID, juz: juz, khatmah: action.round)
                        if !applied { contested.append(action); revert(action) }
                    case "avatar":
                        // Through `sendProgress`, so leaving the house can stop it on its way out.
                        guard !isLeaving(action.circleID) else { break }
                        try await sendProgress(to: action.circleID) {
                            try await remote.updateMe(circleID: action.circleID, avatar: action.avatar)
                        }
                    case "leave":
                        try await remote.leave(circleID: action.circleID)
                        forgetLedger(action.circleID)
                    case "upgrade": try await remote.upgradeOwnedCircles()
                    default: break
                    }
                } catch let failure as SupabaseCircles.Failure where failure.isPermanent || failure.isTurnedAway {
                    // A leave is also the durable exclusion. Keep retrying it without
                    // blocking unrelated houses or spinning on this rejection.
                    if action.kind == "leave" {
                        refusedLeaves.insert(action.id)
                        continue
                    }
                    // Not the database's word on this change: it stays, in its place, and the screen says so.
                    guard failure.isPermanent else {
                        waiting.insert(action.circleID)
                        continue
                    }
                    // Drop it so it can't hold back every later change; a refused creation takes
                    // its provisional house and that house's queued changes with it.
                    if action.kind == "create" {
                        forgetLedger(action.circleID)
                        circles.removeAll { $0.id == action.circleID }
                        pending.removeAll { $0.circleID == action.circleID && $0.id != action.id }
                    }
                    rejected = true
                    if failure.isHouseLimit { houseLimit = true }
                }
                pending.removeAll { $0.id == action.id }
                save()
            }
        } catch {
            failed = true
            if myID.isEmpty {
                pace.looked(failing: SupabaseCircles.serverIsFailing(error))
                lastError = writeFailed ? writeError : Copy.Circle.offline
                return
            }
        }
        leaveRejected = !refusedLeaves.isEmpty
        do {
            let previous = Set(sharing.keys)
            let shown = circles.filter { !$0.code.isEmpty }
            let requestedDay = today
            let fetched = try await remote.myCircles(today: requestedDay)
            pace.looked(failing: false)
            guard requestedDay == today else { syncAgain = true; return }
            // Forget removed memberships, preserving joins that finished during the fetch.
            for id in previous.subtracting(fetched.map(\.id)) {
                sharing[id] = nil
                lastReported[id] = nil
            }
            // A house gone from the server's list without being left: its owner removed this member. It
            // used to vanish without a word.
            removedFrom = shown.first { house in !isLeaving(house.id) && !fetched.contains { $0.id == house.id } }?.name
            let provisional = circles.filter { circle in pending.contains { $0.kind == "create" && $0.circleID == circle.id } }
            let retained = Set((fetched + provisional).map(\.id))
            juzLedger = juzLedger.filter { retained.contains(String($0.key.prefix { $0 != "|" })) }
            circles = fetched + provisional
            for action in pending { apply(action) }
            applyReport()
            save()

            // Only this fresh response can confirm membership. Recheck consent after
            // every await, since leave() may run during the fetch or another PATCH.
            for circle in fetched {
                guard !deleting, sharesProgress(circle.id), let wanted = desiredReport else { continue }
                let ends = DayKey(string: wanted.day).flatMap { dayEnds?($0) }
                let report = Report(day: wanted.day, pages: wanted.pages, target: wanted.target, ends: ends)
                guard lastReported[circle.id] != report else { continue }
                do {
                    try await sendProgress(to: circle.id) {
                        try await remote.reportProgress(circleID: circle.id, day: report.day, pages: report.pages,
                                                        target: report.target, streak: 0, dayEnds: report.ends)
                    }
                    if sharesProgress(circle.id) { lastReported[circle.id] = report }
                } catch { failed = true }
            }
        } catch {
            failed = true
            pace.looked(failing: SupabaseCircles.serverIsFailing(error))
        }
        let changedOwner = contested.contains { action in
            guard let slot = circles.first(where: { $0.id == action.circleID })?.khatmah.first(where: { $0.juz == action.juz }) else { return false }
            return slot.memberID != myID
        }
        // What happened to a change is known only to this sync; being offline, the next one says too.
        let event: String? = removedFrom.map(Copy.Circle.membershipEnded)
            ?? (houseLimit ? Copy.Circle.houseLimit
                : rejected ? Copy.Circle.rejected
                : changedOwner ? Copy.Circle.takenElsewhere : nil)
        if let event { notice.raise(event) }
        lastError = writeFailed ? writeError
            : notice.standing(at: .now)
            ?? (failed ? Copy.Circle.offline : waiting.isEmpty ? nil : Copy.Circle.notAccepted)
    }

    private func sendProgress<T: Sendable>(to id: String, _ work: @escaping @MainActor () async throws -> T) async throws -> T {
        let task = Task { try await work() }
        sending = (id, { task.cancel() })
        defer { sending = nil }
        return try await task.value
    }

    private func isLeaving(_ id: String) -> Bool {
        pending.contains { $0.kind == "leave" && $0.circleID == id }
    }

    func sharesProgress(_ id: String) -> Bool {
        remote == nil || (!myID.isEmpty && sharing[id] == myID && !isLeaving(id))
    }

    /// A restored membership or a lost join reply needs explicit consent on this phone.
    func enableSharing(_ id: String) {
        guard !unavailable, !deleting, !isLeaving(id), !myID.isEmpty, circles.contains(where: { $0.id == id }) else { return }
        sharing[id] = myID
        save()
        Task { await refresh() }
    }

    private func enqueue(_ action: Action) {
        guard !unavailable, !deleting else { return }
        // Trying again answers the last notice; it mustn't stand over a change that worked. What the app sends
        // by itself (Plus's larger houses, at every opening) answers nothing.
        if !["upgrade", "avatar"].contains(action.kind) { notice.clear() }
        if remote != nil { pending.append(action) }
        apply(action)
        save()
        if remote != nil { Task { await refresh() } }
    }

    private func forgetLedger(_ id: String) {
        juzLedger = juzLedger.filter { !$0.key.hasPrefix(id + "|") }
    }

    private func apply(_ action: Action) {
        if action.kind == "leave" {
            if !isRemote { forgetLedger(action.circleID) }
            sharing[action.circleID] = nil
            lastReported[action.circleID] = nil
            circles.removeAll { $0.id == action.circleID }
            return
        }
        guard let c = circles.firstIndex(where: { $0.id == action.circleID }) else { return }
        if action.kind == "avatar" {
            if let m = circles[c].members.firstIndex(where: { $0.id == myID }) { circles[c].members[m].avatar = action.avatar }
            return
        }
        guard let juz = action.juz, let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }) else { return }
        // A part moves only in the round it was confirmed for, as on the server (r37 #2).
        guard circles[c].khatmahsCompleted == action.round else { return }
        switch action.kind {
        case "set":
            guard circles[c].khatmah[j].memberID == myID else { return }
            circles[c].khatmah[j].done = action.done ?? false
            // With a server, the round finishes only when the server accepts the last tick and
            // the next roster says so (r37 #3). Until then all thirty stay read here, and nothing
            // announces a family finish the server might still refuse. On the phone alone it
            // finishes at once.
            if !isRemote && circles[c].khatmah.count == 30 && circles[c].khatmah.allSatisfy(\.done) {
                circles[c].khatmahsCompleted += 1
                for i in circles[c].khatmah.indices { circles[c].khatmah[i].done = false }
            }
        case "take":
            if !circles[c].khatmah[j].done && (circles[c].khatmah[j].memberID == action.expected || circles[c].khatmah[j].memberID == myID) {
                circles[c].khatmah[j].memberID = myID
            }
        case "release":
            if circles[c].khatmah[j].memberID == myID && !circles[c].khatmah[j].done { circles[c].khatmah[j].memberID = nil }
        default: break
        }
    }

    /// Undoes what `apply` showed for an action the server refused, so the refusal stands even
    /// when the fetch that follows fails. Only where the action took effect.
    private func revert(_ action: Action) {
        guard let c = circles.firstIndex(where: { $0.id == action.circleID }), circles[c].khatmahsCompleted == action.round,
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == action.juz }) else { return }
        let slot = circles[c].khatmah[j]
        switch action.kind {
        case "set":
            if slot.memberID == myID, slot.done == action.done { circles[c].khatmah[j].done = !(action.done ?? false) }
        case "take":
            if slot.memberID == myID, action.expected != myID, !slot.done { circles[c].khatmah[j].memberID = action.expected }
        case "release":
            if slot.memberID == nil, !slot.done { circles[c].khatmah[j].memberID = myID }
        default: break
        }
    }

    /// The first sign-in. Houses drafted before it named this phone with an empty id; they name
    /// the account now, so a part open in the reader stays this reader's (r37 #6).
    private func adoptAccount(_ account: String) {
        let previous = myID
        myID = account
        draftID = nil
        for c in circles.indices where circles[c].code.isEmpty {
            circles[c].members = circles[c].members.map { m in
                m.id == previous ? CircleMember(id: account, name: m.name, todayPages: m.todayPages, todayTarget: m.todayTarget,
                                                streak: m.streak, avatar: m.avatar) : m
            }
            for j in circles[c].khatmah.indices where circles[c].khatmah[j].memberID == previous {
                circles[c].khatmah[j].memberID = account
            }
            if circles[c].ownerID == previous { circles[c].ownerID = account }
        }
    }

    func create(name: String, myName: String, avatar: String? = nil, dedication: String? = nil, premium: Bool = false) {
        guard !unavailable, !deleting else { return }
        // A name the server would refuse once clipped: the refusal deleted the draft (r44 #8).
        guard !myName.clipped(toScalars: 40).isEmpty else { lastError = Copy.Circle.nameTooLong; return }
        guard canAddHouse(premium: premium) else { lastError = Copy.Circle.houseLimit; return }
        if isRemote && myID.isEmpty && draftID == nil {
            do { draftID = try CircleSessionKeychain.beginDraft(project: project) }
            catch { lastError = Copy.Circle.storageFailed; return }
        }
        // The database's limits (circles.name 60, members.name 40, dedication 80): longer input
        // would be refused for good.
        // The server's limits count Unicode scalars (r43 #4); an empty name takes the default.
        let clippedName = name.clipped(toScalars: 60)
        let name = clippedName.isEmpty ? Copy.Circle.defaultName : clippedName
        let myName = myName.clipped(toScalars: 40)
        let dedication = dedication.map { $0.clipped(toScalars: 80) }
            .flatMap { $0.isEmpty ? nil : $0 }
        let id = UUID().uuidString
        let me = CircleMember(id: myID, name: myName, todayPages: 0, todayTarget: 0, streak: 0, avatar: avatar)
        var circle = ReadingCircle(id: id, name: name, code: remote == nil ? KhatmahSplit.makeCode() : "", members: [me],
                                   khatmah: KhatmahSplit.assign(memberIDs: [myID]), dedication: dedication)
        circle.ownerID = myID
        circles.append(circle)
        selectedID = id
        enqueue(Action(kind: "create", circleID: id, name: name, memberName: myName, avatar: avatar,
                       dedication: dedication, limit: Self.memberLimit(premium: premium)))
        Analytics.track(.circleCreated)
    }

    func join(code: String, myName: String, avatar: String?, premium: Bool) async -> Bool {
        guard !unavailable else { lastError = Copy.Circle.storageFailed; return false }
        // A name the server would refuse once clipped (r44 #8).
        guard !myName.clipped(toScalars: 40).isEmpty else { lastError = Copy.Circle.nameTooLong; return false }
        // Joining a house again (its code) is allowed at the limit; a new one is not.
        guard house(withCode: code) != nil || canAddHouse(premium: premium) else { lastError = Copy.Circle.houseLimit; return false }
        guard let remote else { lastError = Copy.Circle.joinSoon; return false }
        guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
        do {
            let account = try await remote.userID()
            guard !deleting else { return false }
            if myID.isEmpty {
                adoptAccount(account)
                guard save() else { return false }
            }
            let id = try await remote.join(code: code.trimmingCharacters(in: .whitespacesAndNewlines),
                                           memberName: myName.clipped(toScalars: 40))
            guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
            guard !isLeaving(id) else { lastError = Copy.Circle.leaving; return false }
            sharing[id] = myID
            lastReported[id] = nil
            selectedID = id
            notice.clear()
            // Queued with the membership, so the face reaches the house even if the connection drops now.
            if let avatar {
                pending.removeAll { $0.kind == "avatar" && $0.circleID == id }
                pending.append(Action(kind: "avatar", circleID: id, avatar: avatar))
            }
            guard save() else { return false }
            await refresh()
            Analytics.track(.circleJoined)
            return true
        } catch SupabaseCircles.Failure.codeNotFound {
            lastError = Copy.Circle.joinFailed
        } catch SupabaseCircles.Failure.authLost {
            // Forget the lost account first; joining again starts a new one (r44 #1).
            forgetLostAccount()
            await remote.startOver()
        } catch { lastError = Copy.Circle.connectionFailed }
        return false
    }

    /// Your face in every house you're in. The latest choice replaces one still waiting to be sent.
    func setAvatar(_ avatar: String?) {
        for circle in circles where !isLeaving(circle.id) {
            guard let me = circle.members.first(where: { $0.id == myID }), me.avatar != avatar else { continue }
            pending.removeAll { $0.kind == "avatar" && $0.circleID == circle.id }
            enqueue(Action(kind: "avatar", circleID: circle.id, avatar: avatar))
        }
    }

    func setJuzDone(_ juz: Int, in circleID: String, done: Bool) {
        guard let circle = circles.first(where: { $0.id == circleID }),
              let slot = circle.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, slot.done != done else { return }
        withdraw(juz, in: circleID, round: circle.khatmahsCompleted)
        enqueue(Action(kind: "set", circleID: circleID, juz: juz, done: done, round: circle.khatmahsCompleted))
    }

    /// Drops what is still waiting to be said about a part: only its last word matters. Offline, a tick and its
    /// «تراجُع» went out one after the other, and the tick alone could finish the whole family's khatmah.
    /// One being sent this moment stays, and what follows it answers it.
    private func withdraw(_ juz: Int, in circleID: String, round: Int) {
        pending.removeAll { $0.kind == "set" && $0.circleID == circleID && $0.juz == juz && $0.round == round && $0.id != sendingID }
    }

    func toggleJuz(_ juz: Int, in circleID: String) {
        guard let slot = circles.first(where: { $0.id == circleID })?.khatmah.first(where: { $0.juz == juz }) else { return }
        setJuzDone(juz, in: circleID, done: !slot.done)
    }

    func assignment(_ part: FamilyPart) -> JuzSlot? {
        guard let house = self.house(for: part),
              house.khatmahsCompleted == part.round, house.code.isEmpty || sharesProgress(house.id) else { return nil }
        return house.khatmah.first { $0.juz == part.juz && $0.memberID == myID }
    }

    func creditedVerses(for part: FamilyPart) -> Set<VerseRef> {
        juzLedger[resolved(part).key] ?? []
    }

    /// Undo in the family history affects only this assignment, including its automatic completion.
    func uncreditRead(_ verse: VerseRef, for part: FamilyPart) {
        let part = resolved(part)
        guard let slot = assignment(part), juzLedger[part.key]?.remove(verse) != nil else { return }
        if slot.done { setJuzDone(part.juz, in: part.circleID, done: false) }
        else { save() }
    }

    /// Verses just marked read: each counts toward the juz it belongs to, in every house where
    /// that juz is yours and not yet done this round. When all of a juz's own verses are in,
    /// its window is done. Only reading done while the juz was yours counts.
    ///
    /// Returns what it added, part by part, for `takeBack`.
    @discardableResult
    func creditRead(_ verses: [VerseRef], quran: Quran) -> [FamilyCredit] {
        var changed = false
        var credits: [FamilyCredit] = []
        for circle in circles where circle.code.isEmpty || sharesProgress(circle.id) {
            let round = circle.khatmahsCompleted
            // Forget earlier rounds of this house.
            for key in juzLedger.keys where key.hasPrefix(circle.id + "|") && !key.hasPrefix("\(circle.id)|\(round)|") {
                juzLedger[key] = nil; changed = true
            }
            for slot in circle.khatmah where slot.memberID == myID && !slot.done {
                let mine = verses.filter { quran.juz(of: $0) == slot.juz }
                guard !mine.isEmpty else { continue }
                let part = FamilyPart(circleID: circle.id, round: round, juz: slot.juz), key = part.key
                let added = Set(mine).subtracting(juzLedger[key] ?? [])
                juzLedger[key, default: []].formUnion(mine)
                changed = true
                let finished = juzLedger[key]!.count >= Self.verseCount(inJuz: slot.juz, quran: quran)
                if finished { setJuzDone(slot.juz, in: circle.id, done: true) }
                credits.append(FamilyCredit(part: part, verses: added, finished: finished))
            }
        }
        if changed { save() }
        return credits
    }

    /// «تراجُع»: exactly the verses one mark added, a part it finished reopened with them. Verses credited
    /// before it stay, and so does a part that has moved on or been ticked by other means since.
    func takeBack(_ credits: [FamilyCredit]) {
        var changed = false
        for credit in credits {
            let part = resolved(credit.part)
            // First, even when the part is no longer this reader's: a tick still waiting would take it back
            // from whoever holds it now and mark it read.
            if credit.finished { withdraw(part.juz, in: part.circleID, round: part.round); changed = true }
            guard let slot = assignment(part), !slot.done || credit.finished, juzLedger[part.key] != nil else { continue }
            juzLedger[part.key]?.subtract(credit.verses)
            changed = true
            if slot.done { setJuzDone(part.juz, in: part.circleID, done: false) }
        }
        if changed { save() }
    }

    /// A verse unmarked in the personal reader: it no longer counts for parts still open. A
    /// finished part keeps its record (removing a verse there left it done with one missing:
    /// r28 #6); «تراجُع» on the part itself is the way to reopen it.
    func uncreditRead(_ verse: VerseRef) {
        var changed = false
        for circle in circles where circle.code.isEmpty || sharesProgress(circle.id) {
            for slot in circle.khatmah where slot.memberID == myID && !slot.done {
                let key = FamilyPart(circleID: circle.id, round: circle.khatmahsCompleted, juz: slot.juz).key
                if juzLedger[key]?.remove(verse) != nil { changed = true }
            }
        }
        if changed { save() }
    }

    /// «تراجُع» on a done part. A part finished by reading has every verse in its record, so it
    /// reopened with nothing to read and no way to finish it again (r28 #4): its last verse is
    /// given back. A paper tick keeps whatever was really read.
    func undoJuz(_ juz: Int, in circleID: String, quran: Quran) {
        guard let circle = circles.first(where: { $0.id == circleID }),
              let slot = circle.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, slot.done else { return }
        let key = FamilyPart(circleID: circleID, round: circle.khatmahsCompleted, juz: juz).key
        if let read = juzLedger[key], read.count >= Self.verseCount(inJuz: juz, quran: quran), let last = read.max() {
            juzLedger[key]?.remove(last)
            save()
        }
        setJuzDone(juz, in: circleID, done: false)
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

    /// Takes a part from `holder` (nil: a free part). The holder is the one named when it was
    /// offered: if the part has moved since, nothing changes and the family's list is said to be new.
    /// `round` is the one on screen when it was offered: a transfer confirmed in one round never
    /// takes a part in the next, even when it waited offline (r37 #2).
    func takeJuz(_ juz: Int, in circleID: String, from holder: String?, round: Int) {
        guard let house = circles.first(where: { $0.id == circleID }),
              let slot = house.khatmah.first(where: { $0.juz == juz }), !slot.done else { return }
        guard house.khatmahsCompleted == round, slot.memberID == holder else { announce(Copy.Circle.takenElsewhere); return }
        enqueue(Action(kind: "take", circleID: circleID, juz: juz, round: round, expected: holder))
    }

    func releaseJuz(_ juz: Int, in circleID: String, round: Int) {
        guard let house = circles.first(where: { $0.id == circleID }), house.khatmahsCompleted == round,
              let slot = house.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, !slot.done else { return }
        enqueue(Action(kind: "release", circleID: circleID, juz: juz, round: round))
    }

    func nextJuz(in circle: ReadingCircle) -> JuzSlot? { circle.khatmah.first { $0.memberID == myID && !$0.done } }

    func redistribute(_ circleID: String) {
        guard remote == nil, let c = circles.firstIndex(where: { $0.id == circleID }) else { return }
        circles[c].khatmah = KhatmahSplit.assign(memberIDs: circles[c].members.map(\.id))
        save()
    }

    func reportProgress(day: DayKey, pages: Int, target: Int, streak: Int) {
        show(Report(day: day.description, pages: pages, target: target))
        guard remote != nil, !circles.isEmpty || !pending.isEmpty else { return }
        Task { await refresh() }
    }

    private func show(_ report: Report) {
        let previousDay = today
        today = report.day
        desiredReport = report
        // Yesterday's totals must never appear as today's before the first server refresh.
        if !demo && previousDay != today {
            for c in circles.indices {
                for m in circles[c].members.indices {
                    circles[c].members[m].todayPages = 0
                    circles[c].members[m].todayTarget = 0
                }
            }
        }
        applyReport()
        save()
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

    func leave(_ circleID: String) -> Bool {
        guard !unavailable, !deleting else { return false }
        if isLeaving(circleID) { return save() }
        if !isRemote {
            let previous = circles
            let ledger = juzLedger
            apply(Action(kind: "leave", circleID: circleID))
            if save() { return true }
            circles = previous
            juzLedger = ledger
            return false
        }
        if sending?.circleID == circleID { sending?.cancel() }
        // Keep a pending create so its idempotent retry can recover the real id for leave.
        pending.removeAll { $0.circleID == circleID && $0.kind != "create" }
        enqueue(Action(kind: "leave", circleID: circleID))
        return !writeFailed
    }

    /// Deletes what this phone put on the server (every house left, the anonymous account
    /// removed) and forgets that account: nothing is sent again until a house is created or
    /// joined. Reading, prayers and settings stay on the phone.
    /// Returns true only once the server confirms the deletion, or when this phone never had an
    /// account, and after local cleanup. Failed server requests leave the account intact.
    func deleteMyData() async -> Bool {
        guard !unavailable, !deleting else { return false }
        // An account the server had already ended stays in its houses there, whatever is deleted now.
        deletedOnPhoneOnly = ((try? files.read(Bool.self, Self.lostAccount)) ?? nil) == true
        // Set before the first wait, so no sync or join can start while this runs.
        deleting = true
        defer { deleting = false }
        if let syncing { await syncing.value }
        if let remote {
            // Asked of the saved session, not `myID`: a first join that failed has an account
            // on the server while `myID` is still empty.
            let deleted: String?
            do { deleted = try await remote.deleteExistingAccount() }
            // The session was ended by the server: nothing more can be asked of it there, so only
            // this phone's copy goes, and it says so honestly (r44 #2).
            catch SupabaseCircles.Failure.authLost {
                deleted = nil
                deletedOnPhoneOnly = true
                await remote.startOver()
            }
            catch { lastError = Copy.Settings.deleteFailed; return false }
            // The server confirmed. If the phone refuses to forget the credentials, remember
            // which account was deleted so a relaunch never resumes it.
            do {
                if let deleted { try files.write(deleted, "circle-deleted-account") }
                try files.remove("state")
                // House files set aside earlier still name the relatives and their codes.
                try files.removeSetAside()
                try CircleSessionKeychain.delete()
                try files.remove("circle-deleted-account")
                try files.remove(Self.lostAccount)
            } catch {
                unavailable = true
            }
            myID = ""
            draftID = nil
            writeFailed = false
        }
        circles = []
        pending = []
        realIDs = [:]
        juzLedger = [:]
        desiredReport = nil
        lastReported = [:]
        sharing = [:]
        leaveRejected = false
        today = nil
        notice.clear()
        lastError = unavailable ? Copy.Circle.storageFailed : nil
        save()
        return !unavailable && !writeFailed
    }
    func upgradeOwnedCircles() {
        guard remote != nil, !myID.isEmpty || !pending.isEmpty else { return }
        if !pending.contains(where: { $0.kind == "upgrade" }) { enqueue(Action(kind: "upgrade", circleID: "")) }
    }

    func removeMember(_ memberID: String, from circleID: String) async {
        guard !unavailable, !deleting else { return }
        guard let remote else {
            if let c = circles.firstIndex(where: { $0.id == circleID }) {
                circles[c].members.removeAll { $0.id == memberID }
                redistribute(circleID)
            }
            return
        }
        await asOwner { try await remote.removeMember(circleID: circleID, memberID: memberID) }
    }

    func rotateCode(_ circleID: String) async {
        guard !unavailable, !deleting else { return }
        guard let remote else {
            if let c = circles.firstIndex(where: { $0.id == circleID }) { circles[c].code = KhatmahSplit.makeCode(); save() }
            return
        }
        await asOwner { try await remote.rotateCode(circleID: circleID) }
    }

    /// Something only the house's owner may do. The house can pass to someone else unseen (its owner
    /// 30 days away): that was called a connection fault, and trying again could never work. The new
    /// roster takes the owner's buttons away.
    private func asOwner(_ work: @MainActor () async throws -> Void) async {
        do {
            try await work()
            notice.clear()
            await refresh()
        } catch let failure as SupabaseCircles.Failure where failure.isOwnerOnly {
            announce(Copy.Circle.ownerChanged)
            await refresh()
        } catch {
            announce(Copy.Circle.connectionFailed)
        }
    }

    func inviteURL(for circle: ReadingCircle) -> URL { URL(string: "\(Config.inviteScheme)://join/\(circle.code)")! }
    private var writeError: String { leaving ? Copy.Circle.leaveNotSaved : Copy.Circle.notSaved }

    @discardableResult
    private func save() -> Bool {
        guard !unavailable else { return false }
        guard !demo, let account = myID.isEmpty ? draftID : myID else { return true }
        let state = Snapshot(version: 1, project: project, account: account, circles: circles,
                             pending: pending, sharing: sharing, ledger: juzLedger, reportDay: today)
        do {
            try files.write(state, "state")
            if writeFailed { lastError = nil }
            writeFailed = false
            return true
        } catch {
            writeFailed = true
            lastError = writeError
            return false
        }
    }
}

/// AfterFirstUnlockThisDeviceOnly keeps anonymous membership across reinstall on this device.
private enum CircleSessionKeychain {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.khatmatalbait.circles",
         kSecAttrAccount as String: "anonymous-session"]
    }
    struct Credential: Codable {
        let project: String
        let session: SupabaseCircles.Session?
        let draftID: String?
    }

    // An offline first create may trigger signup only on the device that drafted it.
    // Add, never replace: a concurrent sign-in might already have saved a session.
    static func beginDraft(project: String) throws -> String {
        let id = "draft-" + UUID().uuidString
        try store(Credential(project: project, session: nil, draftID: id), addOnly: true)
        return id
    }

    static func restore(files: CircleFiles, project: String) throws -> Credential? {
        let current = try load()
        if let current, !current.project.isEmpty && current.project != project {
            try files.quarantineState()
            throw SupabaseCircles.Failure.decoding
        }
        let legacy = try files.read(SupabaseCircles.Session.self, "supabase-session")
        if let legacy, let current, legacy.userID != current.session?.userID {
            // A stale file must never supersede the device's Keychain.
            try files.remove("supabase-session")
        }
        let saved = current ?? legacy.map { Credential(project: project, session: $0, draftID: nil) }
        if let deleted = try files.read(String.self, "circle-deleted-account") {
            try files.removeSetAside()
            if saved?.session?.userID == deleted {
                try files.remove("supabase-session")
                try files.remove("state")
                try delete()
                try files.remove("circle-deleted-account")
                return nil
            }
            try files.remove("circle-deleted-account")
        }
        if let session = saved?.session {
            guard !session.userID.isEmpty else { throw SupabaseCircles.Failure.decoding }
            if current?.project != project {
                try save(session, project: project)
                guard let verified = try load(), verified.project == project,
                      verified.session?.userID == session.userID else { throw SupabaseCircles.Failure.decoding }
            }
        }
        return saved
    }

    private static func load() throws -> Credential? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        if let stored = try? JSONDecoder().decode(Credential.self, from: data) {
            guard (stored.session != nil) != (stored.draftID != nil) else { throw SupabaseCircles.Failure.decoding }
            return stored
        }
        let legacy = try JSONDecoder().decode(SupabaseCircles.Session.self, from: data)
        return Credential(project: "", session: legacy, draftID: nil)
    }
    static func save(_ session: SupabaseCircles.Session, project: String) throws {
        try store(Credential(project: project, session: session, draftID: nil))
    }
    private static func store(_ stored: Credential, addOnly: Bool = false) throws {
        let attributes: [String: Any] = [kSecValueData as String: try JSONEncoder().encode(stored),
                                        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var status = addOnly ? errSecItemNotFound : SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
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
