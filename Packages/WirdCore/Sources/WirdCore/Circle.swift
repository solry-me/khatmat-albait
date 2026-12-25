import Foundation

public struct CircleMember: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public var name: String
    public var todayPages: Int
    public var todayTarget: Int
    public var streak: Int
    /// Illustrated avatar the member picked: baba, mama, son, daughter, jadd, jaddah.
    public var avatar: String?
    /// Joined after the house's last khatmah was finished, so it isn't theirs.
    public var joinedSince: Bool?
    /// The parts of that khatmah this member read, in order; nil once the next one has been begun.
    public var finishedParts: [Int]?

    public init(id: String, name: String, todayPages: Int, todayTarget: Int, streak: Int, avatar: String? = nil, joinedSince: Bool? = nil,
                finishedParts: [Int]? = nil) {
        self.id = id; self.name = name; self.todayPages = todayPages; self.todayTarget = todayTarget; self.streak = streak
        self.avatar = avatar; self.joinedSince = joinedSince; self.finishedParts = finishedParts
    }

    public var isDoneToday: Bool { todayTarget > 0 && todayPages >= todayTarget }
    public var progress: Double { todayTarget == 0 ? 0 : min(1, Double(todayPages) / Double(todayTarget)) }
}

public struct JuzSlot: Codable, Hashable, Sendable, Identifiable {
    public let juz: Int
    public var memberID: String?
    public var done: Bool
    public var id: Int { juz }
    public init(juz: Int, memberID: String?, done: Bool) { self.juz = juz; self.memberID = memberID; self.done = done }
}

public struct ReadingCircle: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public var name: String
    /// Short invite code, e.g. "K7Q2MXAF".
    public var code: String
    public var ownerID: String?
    public var members: [CircleMember]
    public var khatmah: [JuzSlot]
    public var khatmahsCompleted: Int
    /// When the last of them was finished; nil when none was, or on a server that doesn't say.
    public var finishedAt: Date?
    /// Optional line such as «ختمة لروح الوالد» (a common reason families do a khatmah together).
    public var dedication: String?

    public init(id: String, name: String, code: String, members: [CircleMember], khatmah: [JuzSlot],
                khatmahsCompleted: Int = 0, dedication: String? = nil) {
        self.id = id; self.name = name; self.code = code; self.members = members; self.khatmah = khatmah
        self.khatmahsCompleted = khatmahsCompleted; self.dedication = dedication
    }

    public var doneTodayCount: Int { members.filter(\.isDoneToday).count }
    public var juzDoneCount: Int { khatmah.filter(\.done).count }

    /// Those whose khatmah the last one was.
    public var finishers: [CircleMember] { members.filter { $0.joinedSince != true } }

    /// A khatmah was finished here, with this member, and nothing of the next has been read.
    public func hasJustFinished(for myID: String) -> Bool {
        juzDoneCount == 0 && khatmahsCompleted > 0 && finishers.contains { $0.id == myID }
    }

    /// Unfinished parts no one holds, in order.
    public var freeParts: [JuzSlot] {
        khatmah.filter { !$0.done && $0.memberID == nil }.sorted { $0.juz < $1.juz }
    }

    /// The part to offer someone helping: the first unfinished part no one holds; only when every
    /// unfinished part is held, the first one someone else holds (taking it asks its holder's name).
    public func helpPart(for myID: String) -> JuzSlot? {
        freeParts.first ?? khatmah.sorted { $0.juz < $1.juz }.first { !$0.done && $0.memberID != myID }
    }
}

public enum KhatmahSplit {
    /// Splits the 30 juz into contiguous blocks, one per member, sizes differing by at most one.
    /// 5 members -> 6 juz each; 4 members -> 8, 8, 7, 7.
    public static func assign(memberIDs: [String], juzCount: Int = Quran.juzCount) -> [JuzSlot] {
        guard !memberIDs.isEmpty else { return (1...juzCount).map { JuzSlot(juz: $0, memberID: nil, done: false) } }
        let n = memberIDs.count
        let sizes = WirdPlanner.prayerSplit(juzCount, parts: n)
        var slots: [JuzSlot] = []
        var juz = 1
        for (i, size) in sizes.enumerated() {
            for _ in 0..<size {
                slots.append(JuzSlot(juz: juz, memberID: memberIDs[i], done: false))
                juz += 1
            }
        }
        return slots
    }

    /// Invite codes without look-alike characters (no 0/O, 1/I/L).
    public static func makeCode(length: Int = 8) -> String {
        let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
        return String((0..<length).map { _ in alphabet.randomElement()! })
    }
}
