import Foundation

/// What a member does to one part of the house's khatmah. It shows on the phone at once, waits for a connection
/// if there is none, and is taken back if the server refuses it.
public struct PartChange: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// Ticked as read, or the tick taken back.
        case set(done: Bool)
        /// Taken over from `holder`, the one named when it was offered (nil: a part no one held).
        case take(from: String?)
        /// Given back, for anyone to take.
        case release
    }

    public let juz: Int
    /// The round it was confirmed for (`khatmahsCompleted` then). A part moves only in that round, as on the
    /// server (r37 #2).
    public let round: Int
    public let kind: Kind

    public init(juz: Int, round: Int, kind: Kind) { self.juz = juz; self.round = round; self.kind = kind }

    /// Whether a tick still stands after what its reader did next. Taking the part, seen with a relative before the
    /// tick got through, agrees with it; taking the tick back or giving the part away doesn't.
    public func stands(after later: [PartChange]) -> Bool {
        kind == .set(done: true) && !later.contains { $0.juz == juz && ($0.kind == .set(done: false) || $0.kind == .release) }
    }
}

extension ReadingCircle {
    /// Shows a change made by the member `me`. False, and nothing changes, when it no longer fits the house.
    ///
    /// `finishesRound`: a house kept on this phone alone begins its next round with the last tick. With a
    /// server the round finishes only when it accepts that tick and its next roster says so (r37 #3): until then
    /// all thirty stay read here, and nothing announces a family finish the server might still refuse.
    public mutating func apply(_ change: PartChange, by me: String, finishesRound: Bool) -> Bool {
        guard khatmahsCompleted == change.round, let j = khatmah.firstIndex(where: { $0.juz == change.juz }) else { return false }
        switch change.kind {
        case .set(let done):
            guard khatmah[j].memberID == me else { return false }
            khatmah[j].done = done
            if finishesRound && khatmah.count == Quran.juzCount && khatmah.allSatisfy(\.done) {
                khatmahsCompleted += 1
                for i in khatmah.indices { khatmah[i].done = false }
            }
        case .take(let holder):
            guard !khatmah[j].done, khatmah[j].memberID == holder || khatmah[j].memberID == me else { return false }
            khatmah[j].memberID = me
        case .release:
            guard !khatmah[j].done, khatmah[j].memberID == me else { return false }
            khatmah[j].memberID = nil
        }
        return true
    }

    /// Whether a refused change is because a relative holds the part now, which is said to the reader. Not once its
    /// round is over and the parts are shared out again (the reply to a khatmah's last tick, lost on the way), nor of
    /// a part no one holds (one given back, its reply lost).
    public func isWithRelative(_ change: PartChange, me: String) -> Bool {
        guard khatmahsCompleted == change.round, let slot = khatmah.first(where: { $0.juz == change.juz }) else { return false }
        return slot.memberID != nil && slot.memberID != me
    }

    /// Undoes what `apply` showed for a change the server refused, so the refusal stands even when the fetch
    /// that follows fails. False where the change is not what stands there now.
    public mutating func revert(_ change: PartChange, by me: String) -> Bool {
        guard khatmahsCompleted == change.round, let j = khatmah.firstIndex(where: { $0.juz == change.juz }) else { return false }
        switch change.kind {
        case .set(let done):
            guard khatmah[j].memberID == me, khatmah[j].done == done else { return false }
            khatmah[j].done = !done
        case .take(let holder):
            guard khatmah[j].memberID == me, holder != me, !khatmah[j].done else { return false }
            // Its holder may have left the house since: then it's no one's.
            khatmah[j].memberID = members.contains { $0.id == holder } ? holder : nil
        case .release:
            guard khatmah[j].memberID == nil, !khatmah[j].done else { return false }
            khatmah[j].memberID = me
        }
        return true
    }
}
