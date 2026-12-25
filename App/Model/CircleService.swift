import Foundation
import Observation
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
    /// The last «حذف بياناتي» could only clear this phone: the server had ended its session.
    private(set) var deletedOnPhoneOnly = false
    /// The file that remembers an account whose session the server ended.
    private static let lostAccount = "circle-lost-account"
    /// The file that keeps a notice until it's seen.
    private static let unseenNotice = "circle-notice"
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
    /// The running sync, or the next pass of it, was asked for the houses too, not only to tell them a page.
    @ObservationIgnored private var wantsLook = false
    /// When this run last had the houses from the server, and for which reading day.
    @ObservationIgnored private var lastLook: (at: Date, day: String?)?
    /// While someone reads, how old the houses may grow before a page read asks for them again: a part being read for
    /// the family can change hands.
    private static let looksLast: TimeInterval = 300
    /// Houses joined since the server was last asked for them: its answer can be from before that.
    @ObservationIgnored private var justJoined: Set<String> = []
    /// The last sync left something unsent or unanswered.
    @ObservationIgnored private var behind = false
    /// Kept in a file until the family tab has shown it: the sync that opens the app, on Home, is the one that learns a
    /// house's owner has removed this member, and the app can be closed before that tab is opened.
    @ObservationIgnored private var notice = SyncNotice() {
        didSet {
            guard !demo, notice.unseen != oldValue.unseen else { return }
            if let text = notice.unseen { try? files.write(text, Self.unseenNotice) } else { try? files.remove(Self.unseenNotice) }
        }
    }
    /// When a reading day ends on this phone, for relatives whose date is already another. The app
    /// answers it (its clock knows Fajr and the city); without it reports go by date alone.
    @ObservationIgnored var dayEnds: (@MainActor (DayKey) -> Date?)?
    /// A house's khatmah has been read to its end since this phone last asked. Told once: what is known is saved with it.
    @ObservationIgnored var finished: (@MainActor (ReadingCircle) -> Void)?
    private var pending: [Action] = []
    /// The change being sent right now.
    @ObservationIgnored private var sendingID: String?
    private(set) var leaveRejected = false
    var leaving: Bool { pending.contains { $0.kind == "leave" } }
    /// House -> account that confirmed joining or creating it on this phone.
    private var sharing: [String: String] = [:]
    @ObservationIgnored private var sending: (circleID: String, cancel: () -> Void)?
    /// Provisional id -> the id the server gave a house created offline. A part opened in the reader before the house
    /// reached the server keeps naming the provisional id, so the passage stays put; everything that looks the part up
    /// resolves it here.
    private var realIDs: [String: String] = [:]
    /// Verses of each assigned juz read for the family in its current round, keyed
    /// "circle|round|juz". Personal khatmah history never counts toward a family window.
    private var juzLedger: [String: Set<VerseRef>] = [:]
    @ObservationIgnored private var desiredReport: Report?
    @ObservationIgnored private var lastReported: [String: Report] = [:]
    /// True while the account is being deleted. Syncs and joins hold off, so nothing can sign
    /// in again or recreate on the server what the deletion is removing.
    private(set) var deleting = false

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

        /// What it does to one part of the khatmah; nil for what concerns the whole house.
        var part: PartChange? {
            guard let juz, let round else { return nil }
            switch kind {
            case "set": return PartChange(juz: juz, round: round, kind: .set(done: done ?? false))
            case "take": return PartChange(juz: juz, round: round, kind: .take(from: expected))
            case "release": return PartChange(juz: juz, round: round, kind: .release)
            default: return nil
            }
        }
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
            if let text = (try? files.read(String.self, Self.unseenNotice)) ?? nil { announce(text) }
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

    /// A house file this version can't read: it was a dead end (every action refused, only a reinstall out, and that
    /// wiped the personal record). The server keeps the houses and the Keychain the account, so it's set aside and the
    /// next refresh brings them back; sharing is asked again by the usual prompt. Only changes still queued are lost.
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
            // Another version's format: set aside, as an undecodable one is.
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

    /// Every house this phone holds a place in: the roster, drafts not yet on the server, and a join the server
    /// confirmed whose roster hasn't arrived yet. A house being left no longer counts.
    var houseCount: Int {
        let leaving = Set(pending.filter { $0.kind == "leave" }.map(\.circleID))
        return Set(circles.map(\.id)).union(sharing.keys).subtracting(leaving).count
    }

    /// The id a house goes by now, for an id taken before the server gave it its real one.
    func resolvedID(_ id: String) -> String { realIDs[id] ?? id }

    func house(_ id: String) -> ReadingCircle? { circles.first { $0.id == id } }

    /// The house a reader part belongs to, even if it was opened under a provisional id.
    func house(for part: FamilyPart) -> ReadingCircle? { house(resolvedID(part.circleID)) }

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
    func refresh() async { await sync(looking: true) }

    /// A family that has read twenty of its thirty parts may finish any evening now.
    var finishIsNear: Bool { circles.contains { countsReading(in: $0) && $0.members.count > 1 && $0.juzDoneCount >= 20 } }

    /// Home shows the family again: asks, unless it has just been asked.
    func refreshIfOld() async {
        if !lookIsNewer(than: 60) { await refresh() }
    }

    /// From the app's half-minute tick: what a failed sync left waiting goes again wherever the reader is, not only
    /// on the family tab, and no sooner than the pace allows.
    func retryWaiting() {
        guard behind, lookIsDue else { return }
        Task { await refresh() }
    }

    /// Whether it's time to ask again; not while an answer is still on its way.
    var lookIsDue: Bool { syncing == nil && pace.isDue(at: .now) }

    private func lookIsNewer(than age: TimeInterval) -> Bool {
        guard let lastLook, lastLook.day == today else { return false }
        let gone = Date.now.timeIntervalSince(lastLook.at)
        return gone >= 0 && gone < age
    }

    private func sync(looking: Bool) async {
        guard !unavailable, !deleting else { return }
        if writeFailed && !save() { return }
        if looking { wantsLook = true }
        if let syncing { syncAgain = true; await syncing.value; return }
        guard let remote, !circles.isEmpty || !myID.isEmpty || !pending.isEmpty else { return }
        let task = Task {
            var passes = 0
            repeat {
                syncAgain = false
                passes += 1
                let looking = wantsLook
                wantsLook = false
                await synchronize(remote, looking: looking)
                // A failing server isn't asked again at once: `retryWaiting` does, in its time.
            } while syncAgain && !unavailable && !writeFailed && !pace.failing && passes < 3
        }
        syncing = task
        await task.value
        syncing = nil
        // Changed after the last pass had read the outbox, with no pass left to send it: it waited for
        // the next poll or tap, and there may be none.
        if syncAgain && !unavailable && !writeFailed && !pace.failing {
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

    /// The server ended this phone's session for good: its houses can't be reached as this account any more. The house
    /// data is set aside and the credentials dropped, so the next join starts a new account, and it says why. (Kept,
    /// every sync said "offline" forever.)
    private func forgetLostAccount() {
        // «حذف بياناتي» can't reach that account from here any more, and must not say it did.
        try? files.write(true, Self.lostAccount)
        try? files.quarantineState()
        try? CircleSessionKeychain.delete()
        myID = ""
        draftID = nil
        forgetHouses()
        announce(Copy.Circle.connectionLost)
        save()
    }

    /// Empties everything kept about the houses, here in memory; the caller saves.
    private func forgetHouses() {
        circles = []
        pending = []
        realIDs = [:]
        juzLedger = [:]
        desiredReport = nil
        lastReported = [:]
        lastLook = nil
        behind = false
        sharing = [:]
        notice.clear()
    }

    /// The family screen shows `lastError` now, so a notice in it has begun to be read.
    func noticeSeen() { notice.seen(lastError, at: .now) }

    /// Says what happened, long enough to be read whatever the next syncs find.
    private func announce(_ text: String) {
        notice.raise(text)
        lastError = notice.standing(at: .now)
    }

    /// What to say when the server couldn't be asked. One that answers «not now» isn't the phone's connection.
    private static func words(for error: Error) -> String {
        SupabaseCircles.isUnavailable(error) ? Copy.Circle.unavailable : Copy.Circle.offline
    }

    private func synchronize(_ remote: SupabaseCircles, looking: Bool) async {
        // A page read, with no one looking at the family: the page is told, and nothing is asked.
        if !looking, pending.isEmpty, lookIsNewer(than: Self.looksLast) {
            guard let error = await tell(circles.filter { !$0.code.isEmpty }, remote) else { return }
            pace.looked(failing: SupabaseCircles.serverIsFailing(error), at: .now)
            behind = true
            lastError = writeFailed ? writeError : notice.standing(at: .now) ?? Self.words(for: error)
            return
        }
        var failure: Error?
        var signedIn = false
        var rejected = false
        var houseLimit = false
        var removedFrom: [String] = []
        var contested: [Action] = []
        var refusedLeaves: Set<String> = []
        // Houses with a change the server turned away for now: their later changes wait behind it.
        var waiting: Set<String> = []
        do {
            let account = try await remote.userID()
            signedIn = true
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
                    memberships = Set(try await remote.myCircles(today: today).map(\.id))
                }
                sendingID = action.id
                defer { sendingID = nil }
                do {
                    switch action.kind {
                    case "create":
                        // A queued action missing what it needs (written by another version) is dropped, not unwrapped:
                        // a crash here repeated on every open.
                        guard let name = action.name, let memberName = action.memberName else { break }
                        let id = try await remote.create(name: name, memberName: memberName, dedication: action.dedication,
                                                         maxMembers: action.limit ?? Self.memberLimit(premium: false), requestID: action.id)
                        memberships = nil
                        for i in pending.indices where pending[i].circleID == action.circleID { pending[i].circleID = id }
                        // Reading counted before the house reached the server moves to its real id.
                        for key in juzLedger.keys where key.hasPrefix(action.circleID + "|") {
                            juzLedger[id + key.dropFirst(action.circleID.count)] = juzLedger.removeValue(forKey: key)
                        }
                        // The draft keeps its roster and parts under the real id until the server's arrive: emptying
                        // them stranded a part open in the reader.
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
                        // Leaving, only what takes a tick back still goes.
                        if memberships?.contains(action.circleID) == true,
                           sharesProgress(action.circleID) || (action.done == false && isLeaving(action.circleID)) {
                            guard let juz = action.juz, let done = action.done, let round = action.round else { break }
                            var accepted = try await sendProgress(to: action.circleID) {
                                try await remote.setJuzDone(circleID: action.circleID, juz: juz, done: done, khatmah: round)
                            }
                            // Read, but no longer this reader's: the parts were shared out again while
                            // the tick waited. Not when the reader has since taken it back or let it go.
                            if !accepted, sharesProgress(action.circleID), let i = pending.firstIndex(where: { $0.id == action.id }),
                               action.part?.stands(after: pending[i...].filter { $0.circleID == action.circleID }.compactMap(\.part)) == true {
                                accepted = try await sendProgress(to: action.circleID) {
                                    try await remote.reclaimJuz(circleID: action.circleID, juz: juz, khatmah: round)
                                }
                                // It is this reader's again: a «take» still waiting for it would only be refused, and say
                                // that a relative has it.
                                if accepted {
                                    pending.removeAll { $0.kind == "take" && $0.circleID == action.circleID && $0.juz == juz && ($0.round ?? round) == round }
                                }
                            }
                            // A refused tick (the part moved, the round moved on) never stands here, even if the fetch
                            // below fails: nothing may announce it.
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
            failure = error
            if myID.isEmpty {
                pace.looked(failing: SupabaseCircles.serverIsFailing(error), at: .now)
                behind = true
                // A join meanwhile may have met a session the server ended, and said so: that is the reason, not the line.
                lastError = writeFailed ? writeError : notice.standing(at: .now) ?? Self.words(for: error)
                return
            }
        }
        leaveRejected = !refusedLeaves.isEmpty
        do {
            // Not signed in, the houses would only ask to be, once more.
            if !signedIn, let failure { throw failure }
            let shown = circles.filter { !$0.code.isEmpty }
            let requestedDay = today
            justJoined = []
            let fetched = try await remote.myCircles(today: requestedDay)
            guard requestedDay == today else {
                pace.looked(failing: false, at: .now)
                syncAgain = true; wantsLook = true
                return
            }
            lastLook = (.now, today)
            // Forget removed memberships, preserving joins that finished during the fetch: also in a house this phone
            // still shows, whose owner had removed this member before.
            let joined = circles.filter { house in justJoined.contains(house.id) && !fetched.contains { $0.id == house.id } }
            for id in Set(sharing.keys).subtracting(fetched.map(\.id)).subtracting(justJoined) {
                sharing[id] = nil
                lastReported[id] = nil
            }
            // A house gone from the server's list without being left: its owner removed this member, and it is said.
            removedFrom = shown.filter { house in !isLeaving(house.id) && !justJoined.contains(house.id) && !fetched.contains { $0.id == house.id } }.map(\.name)
            let provisional = circles.filter { circle in pending.contains { $0.kind == "create" && $0.circleID == circle.id } }
            let retained = Set((fetched + joined + provisional).map(\.id))
            juzLedger = juzLedger.filter { retained.contains(String($0.key.prefix { $0 != "|" })) }
            // One of them may be on the server already, only the answer lost: beside its own draft it showed twice. It
            // stays the draft until its creation, asked again, says which house it is.
            let making = pending.filter { $0.kind == "create" }.compactMap(\.name)
            let known = Dictionary(shown.map { ($0.id, $0.khatmahsCompleted) }, uniquingKeysWith: max)
            circles = fetched.filter { house in
                house.ownerID != myID || sharing[house.id] != nil || shown.contains { $0.id == house.id } || !making.contains(house.name)
            } + joined + provisional
            for action in pending { apply(action) }
            tickReadParts()
            applyReport()
            // Written before the houses are: closed while the reports below are on their way, the app would open
            // without the house and without a word.
            for house in removedFrom { notice.raise(Copy.Circle.membershipEnded(house), again: true) }
            save()
            // Not to someone removed and back before this phone knew of it, if the family finished in between.
            for house in circles where known[house.id].map({ $0 < house.khatmahsCompleted }) == true
                && house.finishers.contains(where: { $0.id == myID }) { finished?(house) }

            let untold = await tell(fetched, remote)
            if let untold { failure = untold }
            // Once for the whole sync: a change or a page the server won't take yet is offered less and less often,
            // like anything asked of a server that fails.
            pace.looked(failing: !waiting.isEmpty || failure.map { SupabaseCircles.serverIsFailing($0) } == true, at: .now)
        } catch {
            failure = error
            pace.looked(failing: SupabaseCircles.serverIsFailing(error), at: .now)
        }
        behind = failure != nil || pending.contains { !refusedLeaves.contains($0.id) }
        let changedOwner = contested.contains { action in
            guard let change = action.part, let house = house(action.circleID) else { return false }
            return house.isWithRelative(change, me: myID)
        }
        // What happened to a change is known only to this sync; being offline, the next one says too. Being removed
        // from a house, raised above, comes before any of it.
        let event = houseLimit ? Copy.Circle.houseLimit : rejected ? Copy.Circle.rejected
            : changedOwner ? Copy.Circle.takenElsewhere : nil
        if removedFrom.isEmpty, let event { notice.raise(event) }
        lastError = writeFailed ? writeError
            : notice.standing(at: .now)
            ?? failure.map { Self.words(for: $0) } ?? (waiting.isEmpty ? nil : Copy.Circle.notAccepted)
    }

    /// Tells these houses today's pages, where they haven't heard them; the error if one couldn't be told. The server
    /// writes only on this member's own row: a house they have been removed from meanwhile hears nothing.
    private func tell(_ houses: [ReadingCircle], _ remote: SupabaseCircles) async -> Error? {
        var failure: Error?
        for house in houses {
            // Asked again for each: leave() may run while another is being told.
            guard !deleting, let report = unheard(by: house.id) else { continue }
            // Unanswered, it may have arrived all the same: then the one before it is news again.
            lastReported[house.id] = nil
            do {
                try await sendProgress(to: house.id) {
                    try await remote.reportProgress(circleID: house.id, day: report.day, pages: report.pages,
                                                    target: report.target, streak: 0, dayEnds: report.ends)
                }
                if sharesProgress(house.id) { lastReported[house.id] = report }
            } catch {
                failure = error
                if SupabaseCircles.serverIsFailing(error) { break }
            }
        }
        return failure
    }

    /// Today's pages, if this house shares them and hasn't been told.
    private func unheard(by id: String) -> Report? {
        guard sharesProgress(id), let wanted = desiredReport else { return nil }
        let ends = DayKey(string: wanted.day).flatMap { dayEnds?($0) }
        let report = Report(day: wanted.day, pages: wanted.pages, target: wanted.target, ends: ends)
        return lastReported[id] == report ? nil : report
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

    /// Whether what is read on this phone counts in a house: one still only on this phone, or one it agreed to
    /// share with.
    func countsReading(in house: ReadingCircle) -> Bool { house.code.isEmpty || sharesProgress(house.id) }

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
        if !["upgrade", "avatar"].contains(action.kind) { notice.answered() }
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
        // On a copy, so a change that no longer fits redraws nothing.
        var house = circles[c]
        if let change = action.part, house.apply(change, by: myID, finishesRound: !isRemote) { circles[c] = house }
    }

    /// Takes back what `apply` showed for an action the server refused.
    private func revert(_ action: Action) {
        guard let change = action.part, let c = circles.firstIndex(where: { $0.id == action.circleID }) else { return }
        var house = circles[c]
        if house.revert(change, by: myID) { circles[c] = house }
    }

    /// The first sign-in. Houses drafted before it named this phone with an empty id; they name the account now, so a
    /// part open in the reader stays this reader's.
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

    /// The database's limits (circles.name, members.name, circles.dedication), in Unicode scalars: longer input would
    /// be refused for good, so it is cut.
    static let houseNameLimit = 60, memberNameLimit = 40, dedicationLimit = 80

    func create(name: String, myName: String, avatar: String? = nil, dedication: String? = nil, premium: Bool = false) {
        guard !unavailable, !deleting else { return }
        // A name the server would refuse once clipped: the refusal deleted the draft.
        guard !myName.clipped(toScalars: Self.memberNameLimit).isEmpty else { lastError = Copy.Circle.nameTooLong; return }
        guard canAddHouse(premium: premium) else { lastError = Copy.Circle.houseLimit; return }
        if isRemote && myID.isEmpty && draftID == nil {
            do { draftID = try CircleSessionKeychain.beginDraft(project: project) }
            catch { lastError = Copy.Circle.storageFailed; return }
        }
        // An empty name takes the default.
        let clippedName = name.clipped(toScalars: Self.houseNameLimit)
        let name = clippedName.isEmpty ? Copy.Circle.defaultName : clippedName
        let myName = myName.clipped(toScalars: Self.memberNameLimit)
        let dedication = dedication.map { $0.clipped(toScalars: Self.dedicationLimit) }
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
        // A name the server would refuse once clipped.
        guard !myName.clipped(toScalars: Self.memberNameLimit).isEmpty else { lastError = Copy.Circle.nameTooLong; return false }
        // Joining a house again (its code) is allowed at the limit; a new one is not.
        guard house(withCode: code) != nil || canAddHouse(premium: premium) else { lastError = Copy.Circle.houseLimit; return false }
        guard let remote else { lastError = Copy.Circle.joinSoon; return false }
        guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
        do {
            let account = try await patiently { try await remote.userID() }
            guard !deleting else { return false }
            if myID.isEmpty {
                adoptAccount(account)
                guard save() else { return false }
            }
            let id = try await patiently {
                try await remote.join(code: code.trimmingCharacters(in: .whitespacesAndNewlines),
                                      memberName: myName.clipped(toScalars: Self.memberNameLimit))
            }
            guard !deleting else { lastError = Copy.Circle.connectionFailed; return false }
            guard !isLeaving(id) else { lastError = Copy.Circle.leaving; return false }
            sharing[id] = myID
            justJoined.insert(id)
            lastReported[id] = nil
            selectedID = id
            notice.answered()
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
            // Forget the lost account first; joining again starts a new one.
            forgetLostAccount()
            await remote.startOver()
        } catch let failure as SupabaseCircles.Failure where failure.isJoinLimit {
            lastError = Copy.Circle.tooManyTries
        } catch { lastError = Self.wordsForAsking(error) }
        return false
    }

    /// Something asked for on the spot, which isn't kept and must be asked for again.
    private static func wordsForAsking(_ error: Error) -> String {
        SupabaseCircles.isUnavailable(error) ? Copy.Circle.tryLater : Copy.Circle.connectionFailed
    }

    /// Asks a server that says «not now» twice more before giving up, each phone after a wait of its own: a family
    /// joins within minutes of each other from one address, and what the server counts, it counts by address.
    private func patiently<T: Sendable>(_ work: @MainActor () async throws -> T) async throws -> T {
        for wait in [2.0, 5.0] {
            do { return try await work() } catch where SupabaseCircles.isUnavailable(error) {}
            try? await Task.sleep(for: .seconds(wait * .random(in: 0.5...1.5)))
        }
        return try await work()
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
        guard !unavailable, !deleting, let circle = house(circleID),
              let slot = circle.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, slot.done != done else { return }
        withdraw(juz, in: circleID, round: circle.khatmahsCompleted)
        enqueue(Action(kind: "set", circleID: circleID, juz: juz, done: done, round: circle.khatmahsCompleted))
    }

    /// Drops what is still waiting to be said about a part: only its last word matters. Offline, a tick and its
    /// «تراجُع» went out one after the other, and the tick alone could finish the whole family's khatmah.
    /// One being sent this moment stays, and what follows it answers it.
    private func withdraw(_ juz: Int, in circleID: String, round: Int, ticksOnly: Bool = false) {
        pending.removeAll {
            $0.kind == "set" && $0.circleID == circleID && $0.juz == juz && $0.round == round && $0.id != sendingID
                && (!ticksOnly || $0.done == true)
        }
    }

    func assignment(_ part: FamilyPart) -> JuzSlot? {
        guard let house = self.house(for: part),
              house.khatmahsCompleted == part.round, countsReading(in: house) else { return nil }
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
        for circle in circles where countsReading(in: circle) {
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
                let finished = juzLedger[key]!.count >= quran.verseCount(inJuz: slot.juz)
                if finished { setJuzDone(slot.juz, in: circle.id, done: true) }
                credits.append(FamilyCredit(part: part, verses: added, finished: finished))
            }
        }
        if changed { save() }
        return credits
    }

    /// A part back with the reader who had read all of it (its tick refused, or never sent, while it was a relative's)
    /// is read: open, it had nothing left to swipe.
    private func tickReadParts() {
        for house in circles where countsReading(in: house) {
            for slot in house.khatmah where slot.memberID == myID && !slot.done {
                let part = FamilyPart(circleID: house.id, round: house.khatmahsCompleted, juz: slot.juz)
                guard creditedVerses(for: part).count >= Quran.shared.verseCount(inJuz: slot.juz) else { continue }
                let tick = Action(kind: "set", circleID: house.id, juz: slot.juz, done: true, round: house.khatmahsCompleted)
                pending.append(tick)
                apply(tick)
                syncAgain = true
            }
        }
    }

    /// «تراجُع»: exactly the verses one mark added, a part it finished reopened with them. Verses credited
    /// before it stay, and so does a part that has moved on or been ticked by other means since.
    func takeBack(_ credits: [FamilyCredit]) {
        var changed = false
        for credit in credits {
            let part = resolved(credit.part)
            // First, even when the part is no longer this reader's: a tick still waiting would take it back
            // from whoever holds it now and mark it read.
            if credit.finished { withdraw(part.juz, in: part.circleID, round: part.round, ticksOnly: true); changed = true }
            // A relative's by now, it can still come back.
            let slot = assignment(part)
            guard slot?.done != true || credit.finished, juzLedger[part.key] != nil else { continue }
            juzLedger[part.key]?.subtract(credit.verses)
            changed = true
            if slot?.done == true { setJuzDone(part.juz, in: part.circleID, done: false) }
        }
        if changed { save() }
    }

    /// A verse unmarked in the personal reader: it no longer counts for parts still open. A finished part keeps its
    /// record (removing a verse there left it done with one missing); «تراجُع» on the part itself is the way to reopen
    /// it.
    func uncreditRead(_ verse: VerseRef) {
        var changed = false
        for circle in circles where countsReading(in: circle) {
            for slot in circle.khatmah where slot.memberID != myID || !slot.done {
                let key = FamilyPart(circleID: circle.id, round: circle.khatmahsCompleted, juz: slot.juz).key
                if juzLedger[key]?.remove(verse) != nil { changed = true }
            }
        }
        if changed { save() }
    }

    /// «تراجُع» on a done part. A part finished by reading has every verse in its record, so it reopened with nothing
    /// to read and no way to finish it again: its last verse is given back. A paper tick keeps whatever was really
    /// read.
    func undoJuz(_ juz: Int, in circleID: String, quran: Quran) {
        guard let circle = house(circleID),
              let slot = circle.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, slot.done else { return }
        let key = FamilyPart(circleID: circleID, round: circle.khatmahsCompleted, juz: juz).key
        if let read = juzLedger[key], read.count >= quran.verseCount(inJuz: juz), let last = read.max() {
            juzLedger[key]?.remove(last)
            save()
        }
        setJuzDone(juz, in: circleID, done: false)
    }

    /// Takes a part from `holder` (nil: a free part). The holder is the one named when it was offered: if the part has
    /// moved since, nothing changes and the family's list is said to be new. `round` is the one on screen when it was
    /// offered: a transfer confirmed in one round never takes a part in the next, even when it waited offline.
    func takeJuz(_ juz: Int, in circleID: String, from holder: String?, round: Int) {
        guard let house = self.house(circleID),
              let slot = house.khatmah.first(where: { $0.juz == juz }), !slot.done else { return }
        guard house.khatmahsCompleted == round, slot.memberID == holder else { announce(Copy.Circle.takenElsewhere); return }
        enqueue(Action(kind: "take", circleID: circleID, juz: juz, round: round, expected: holder))
    }

    func releaseJuz(_ juz: Int, in circleID: String, round: Int) {
        guard let house = self.house(circleID), house.khatmahsCompleted == round,
              let slot = house.khatmah.first(where: { $0.juz == juz }), slot.memberID == myID, !slot.done else { return }
        enqueue(Action(kind: "release", circleID: circleID, juz: juz, round: round))
    }

    func nextJuz(in circle: ReadingCircle) -> JuzSlot? { circle.khatmah.first { $0.memberID == myID && !$0.done } }

    func redistribute(_ circleID: String) {
        guard remote == nil, let c = circles.firstIndex(where: { $0.id == circleID }) else { return }
        circles[c].khatmah = KhatmahSplit.assign(memberIDs: circles[c].members.map(\.id))
        save()
    }

    func reportProgress(day: DayKey, pages: Int, target: Int) {
        show(Report(day: day.description, pages: pages, target: target))
        guard remote != nil, !circles.isEmpty || !pending.isEmpty else { return }
        // With the server failing or the phone offline, it goes with the next try, not with each page. A try already
        // on its way may have told the page before this one, so it is asked for another pass.
        guard !behind || syncing != nil else { return retryWaiting() }
        guard !pending.isEmpty || !lookIsNewer(than: Self.looksLast)
                || circles.contains(where: { !$0.code.isEmpty && unheard(by: $0.id) != nil }) else { return }
        Task { await sync(looking: false) }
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
        for c in circles.indices where countsReading(in: circles[c]) {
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
        // Keep a pending create so its idempotent retry can recover the real id for leave, and a tick taken back:
        // the house would count a part no one has read.
        pending.removeAll { $0.circleID == circleID && $0.kind != "create" && $0.done != false }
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
            // The session was ended by the server: nothing more can be asked of it there, so only this phone's copy
            // goes, and it says so honestly.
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
        forgetHouses()
        leaveRejected = false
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

    /// Something only the house's owner may do. The house can pass to someone else unseen (its owner 30 days away): no
    /// connection fault, and trying again can never work. The new roster takes the owner's buttons away.
    private func asOwner(_ work: @MainActor () async throws -> Void) async {
        do {
            try await work()
            notice.answered()
            await refresh()
        } catch let failure as SupabaseCircles.Failure where failure.isOwnerOnly {
            announce(Copy.Circle.ownerChanged)
            await refresh()
        } catch {
            announce(Self.wordsForAsking(error))
        }
    }

    /// The page that shows the code and opens the app or the App Store; its code is after the #, which browsers
    /// never send. Until the page is published, the link only an iPhone with the app understands.
    func inviteURL(for circle: ReadingCircle) -> URL {
        URL(string: FeatureFlags.invitePage ? "\(Config.invitePageURL)#\(circle.code)" : "\(Config.inviteScheme)://join/\(circle.code)")!
    }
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
