import Foundation
import Observation
import WirdCore

/// Family/friends circles («حلقتي»).
///
/// With `Config.supabaseURL` set, circles live on Supabase (supabase/schema.sql) and every change
/// is applied on the phone first (so taps feel instant), then sent, then re-read from the server.
/// The last server copy is cached on the phone, so the house shows offline. Without a backend
/// (and in screenshot mode) circles live on this device only.
@MainActor
@Observable
final class CircleService {
    var circles: [ReadingCircle] = []
    /// A short Arabic message when the last server call failed (shown in the join sheet).
    var lastError: String?
    private let storage: Storage
    private let demo: Bool
    private let remote: SupabaseCircles?
    /// The wird day members report against, e.g. "2027-02-19" (members on another day show 0 pages).
    private var today: String?
    /// This device's member id: the anonymous Supabase user id, or a local id when on-device.
    private(set) var myID: String

    var isRemote: Bool { remote != nil }

    init(storage: Storage, demo: Bool) {
        self.storage = storage
        self.demo = demo
        if demo {
            myID = "me"
            remote = nil
        } else if FeatureFlags.remoteCircles, let url = URL(string: Config.supabaseURL) {
            let saved = storage.load(SupabaseCircles.Session.self, from: "supabase-session")
            myID = saved?.userID ?? ""
            remote = SupabaseCircles(baseURL: url, anonKey: Config.supabaseAnonKey, session: saved) { session in
                storage.save(session, as: "supabase-session")
            }
        } else {
            if let id = UserDefaults.standard.string(forKey: "memberID") {
                myID = id
            } else {
                let id = UUID().uuidString
                UserDefaults.standard.set(id, forKey: "memberID")
                myID = id
            }
            remote = nil
        }
        if !demo { circles = storage.load([ReadingCircle].self, from: "circles") ?? [] }
    }

    var primary: ReadingCircle? { circles.first }

    /// Free: 1 circle of up to 5. Plus: several circles of up to 30.
    static func memberLimit(premium: Bool) -> Int { premium ? 30 : 5 }
    static func circleLimit(premium: Bool) -> Int { premium ? 10 : 1 }

    // MARK: Sync

    /// Re-reads my circles from the server (no-op on-device).
    func refresh() async {
        // No account until circles are first used (create or join signs in anonymously).
        guard let remote, !circles.isEmpty || !myID.isEmpty else { return }
        do {
            myID = try await remote.userID()
            circles = try await remote.myCircles(today: today)
            lastError = nil
            save()
        } catch {
            lastError = Copy.Circle.offline
        }
    }

    /// Runs a server call, then refreshes. Local state was already updated optimistically.
    private func send(_ work: @escaping (SupabaseCircles) async throws -> Void) {
        guard let remote else { return }
        Task {
            do { try await work(remote) } catch { lastError = Copy.Circle.offline }
            await refresh()
        }
    }

    // MARK: Actions

    func create(name: String, myName: String, avatar: String? = nil, dedication: String? = nil, premium: Bool = false) {
        let code = KhatmahSplit.makeCode()
        let me = CircleMember(id: myID, name: myName, todayPages: 0, todayTarget: 0, streak: 0, avatar: avatar)
        circles.append(ReadingCircle(id: UUID().uuidString, name: name, code: code, members: [me],
                                     khatmah: KhatmahSplit.assign(memberIDs: [myID]), dedication: dedication))
        save()
        Analytics.track(.circleCreated)
        let limit = Self.memberLimit(premium: premium)
        send { remote in
            do {
                try await remote.create(name: name, memberName: myName, code: code, dedication: dedication, maxMembers: limit)
            } catch {
                // A clash with someone else's code is very unlikely; try once more with a new one.
                try await remote.create(name: name, memberName: myName, code: KhatmahSplit.makeCode(), dedication: dedication, maxMembers: limit)
            }
            if let avatar { try await remote.updateMe(avatar: avatar) }
        }
    }

    /// Joins by invite code. Needs the server; returns false (with `lastError`) if it didn't work.
    func join(code: String, myName: String, avatar: String?) async -> Bool {
        guard let remote else { lastError = Copy.Circle.joinSoon; return false }
        do {
            try await remote.join(code: code.trimmingCharacters(in: .whitespaces), memberName: myName)
            if let avatar { try? await remote.updateMe(avatar: avatar) }
            Analytics.track(.circleJoined)
            await refresh()
            return true
        } catch {
            lastError = Copy.Circle.joinFailed
            return false
        }
    }

    func toggleJuz(_ juz: Int, in circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }),
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }) else { return }
        circles[c].khatmah[j].done.toggle()
        if circles[c].khatmah.allSatisfy(\.done) {
            circles[c].khatmahsCompleted += 1
        }
        save()
        send { try await $0.toggleJuz(circleID: circleID, juz: juz) }
    }

    /// Takes a juz nobody has finished yet (someone else's, or a free one), to help.
    func takeJuz(_ juz: Int, in circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }),
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }),
              !circles[c].khatmah[j].done else { return }
        circles[c].khatmah[j].memberID = myID
        save()
        send { try await $0.takeJuz(circleID: circleID, juz: juz) }
    }

    /// Gives one of my unfinished juz back; it becomes free for anyone to take. No reason asked.
    func releaseJuz(_ juz: Int, in circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }),
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }),
              circles[c].khatmah[j].memberID == myID, !circles[c].khatmah[j].done else { return }
        circles[c].khatmah[j].memberID = nil
        save()
        send { try await $0.releaseJuz(circleID: circleID, juz: juz) }
    }

    /// My next unfinished juz in a circle, lowest first.
    func nextJuz(in circle: ReadingCircle) -> JuzSlot? {
        circle.khatmah.first { $0.memberID == myID && !$0.done }
    }

    /// Re-splits the 30 juz between the current members (on-device circles only; the server
    /// re-splits by itself when someone joins or leaves).
    func redistribute(_ circleID: String) {
        guard remote == nil, let c = circles.firstIndex(where: { $0.id == circleID }) else { return }
        circles[c].khatmah = KhatmahSplit.assign(memberIDs: circles[c].members.map(\.id))
        save()
    }

    @ObservationIgnored private var lastReported: (String, Int, Int, Int)?

    func reportProgress(day: DayKey, pages: Int, target: Int, streak: Int) {
        today = day.description
        for c in circles.indices {
            if let m = circles[c].members.firstIndex(where: { $0.id == myID }) {
                circles[c].members[m].todayPages = pages
                circles[c].members[m].todayTarget = target
                circles[c].members[m].streak = streak
            }
        }
        save()
        // Only my daily totals leave the phone: not prayers, not pauses, not which pages.
        let report = (day.description, pages, target, streak)
        guard remote != nil, !circles.isEmpty, lastReported.map({ $0 != report }) ?? true else { return }
        lastReported = report
        guard let remote else { return }
        Task { try? await remote.reportProgress(day: report.0, pages: pages, target: target, streak: streak) }
    }

    func leave(_ circleID: String) {
        circles.removeAll { $0.id == circleID }
        save()
        send { try await $0.leave(circleID: circleID) }
    }

    func inviteURL(for circle: ReadingCircle) -> URL {
        URL(string: "\(Config.inviteScheme)://join/\(circle.code)")!
    }

    private func save() {
        guard !demo else { return }
        storage.save(circles, as: "circles")
    }
}
