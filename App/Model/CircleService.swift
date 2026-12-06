import Foundation
import Observation
import WirdCore

/// Family/friends circles («حلقتي»).
///
/// Until Supabase is configured (`Config.supabaseURL`), circles live on this device only, so the
/// whole flow can be built and tried without an account. `SupabaseCircles` (Supabase/) is the
/// remote backend; the SQL schema is in supabase/schema.sql.
@MainActor
@Observable
final class CircleService {
    var circles: [ReadingCircle] = []
    private let storage: Storage
    private let demo: Bool
    /// This device's member id (anonymous; replaced by the Supabase user id when remote).
    let myID: String

    init(storage: Storage, demo: Bool) {
        self.storage = storage
        self.demo = demo
        if demo {
            myID = "me"
        } else if let id = UserDefaults.standard.string(forKey: "memberID") {
            myID = id
        } else {
            let id = UUID().uuidString
            UserDefaults.standard.set(id, forKey: "memberID")
            myID = id
        }
        if !demo { circles = storage.load([ReadingCircle].self, from: "circles") ?? [] }
    }

    var primary: ReadingCircle? { circles.first }

    /// Free: 1 circle of up to 5. Plus: several circles of up to 30.
    static func memberLimit(premium: Bool) -> Int { premium ? 30 : 5 }
    static func circleLimit(premium: Bool) -> Int { premium ? 10 : 1 }

    func create(name: String, myName: String, avatar: String? = nil, dedication: String? = nil) -> ReadingCircle {
        let me = CircleMember(id: myID, name: myName, todayPages: 0, todayTarget: 0, streak: 0, avatar: avatar)
        let circle = ReadingCircle(id: UUID().uuidString, name: name, code: KhatmahSplit.makeCode(),
                                   members: [me], khatmah: KhatmahSplit.assign(memberIDs: [myID]),
                                   dedication: dedication)
        circles.append(circle)
        save()
        Analytics.track(.circleCreated)
        return circle
    }

    /// Joining needs the server; on-device mode can't look up someone else's code.
    func join(code: String, myName: String) async -> Bool {
        Analytics.track(.circleJoined)
        return false
    }

    func toggleJuz(_ juz: Int, in circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }),
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }) else { return }
        circles[c].khatmah[j].done.toggle()
        if circles[c].khatmah.allSatisfy(\.done) {
            circles[c].khatmahsCompleted += 1
        }
        save()
    }

    /// Takes a juz nobody has finished yet (someone else's, or a free one), to help.
    func takeJuz(_ juz: Int, in circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }),
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }),
              !circles[c].khatmah[j].done else { return }
        circles[c].khatmah[j].memberID = myID
        save()
    }

    /// Gives one of my unfinished juz back; it becomes free for anyone to take. No reason asked.
    func releaseJuz(_ juz: Int, in circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }),
              let j = circles[c].khatmah.firstIndex(where: { $0.juz == juz }),
              circles[c].khatmah[j].memberID == myID, !circles[c].khatmah[j].done else { return }
        circles[c].khatmah[j].memberID = nil
        save()
    }

    /// My next unfinished juz in a circle, lowest first.
    func nextJuz(in circle: ReadingCircle) -> JuzSlot? {
        circle.khatmah.first { $0.memberID == myID && !$0.done }
    }

    /// Re-splits the 30 juz between the current members.
    func redistribute(_ circleID: String) {
        guard let c = circles.firstIndex(where: { $0.id == circleID }) else { return }
        circles[c].khatmah = KhatmahSplit.assign(memberIDs: circles[c].members.map(\.id))
        save()
    }

    func reportProgress(pages: Int, target: Int, streak: Int) {
        for c in circles.indices {
            if let m = circles[c].members.firstIndex(where: { $0.id == myID }) {
                circles[c].members[m].todayPages = pages
                circles[c].members[m].todayTarget = target
                circles[c].members[m].streak = streak
            }
        }
        save()
    }

    func leave(_ circleID: String) {
        circles.removeAll { $0.id == circleID }
        save()
    }

    func inviteURL(for circle: ReadingCircle) -> URL {
        URL(string: "\(Config.inviteScheme)://join/\(circle.code)")!
    }

    private func save() {
        guard !demo else { return }
        storage.save(circles, as: "circles")
    }
}
