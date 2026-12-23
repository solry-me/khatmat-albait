/// When the mushaf's card and the tab bar step aside, as in a book app: reading on (scrolling down) sends them
/// away, scrolling back a little brings them back. Nothing else does, whatever else moves the page: a verse marked,
/// a page turned, the bounce at an end. (An earlier version hid the bar after a verse; owner, 23 Dec 2026: "the tab
/// hiding is very inconsistent".)
public struct ReadingMotion: Equatable, Sendable {
    /// How far a finger reads on before they go, and back before they return: a little more, so a hand that wavers
    /// doesn't call them.
    static let on = 36.0, back = 56.0
    /// Not this close to the end: the foot of a page has a pull of its own, and moving the bar under it would turn it.
    static let end = 90.0
    /// Pulled down past the top, there is nothing left to scroll back to.
    static let top = 24.0

    private var last: Double?
    private var from = 0.0
    private var down = false

    public init() {}

    /// The page is at `y` between `top` and `end` (its places of rest), moved by a finger or the glide it left.
    /// - Returns: true to send them away, false to bring them back, nil to leave them.
    public mutating func moved(to y: Double, top: Double, end: Double, hidden: Bool) -> Bool? {
        if hidden, y < top - Self.top { return false }
        // Past either end the page only bounces.
        let now = min(max(y, top), max(top, end))
        // The page shrank and now ends above where it was: it settles higher up by itself.
        if let last, last > max(top, end) { self.last = nil }
        guard let last else { self.last = now; from = now; return nil }
        if now != last, (now > last) != down { down = now > last; from = last }
        self.last = now
        if down, !hidden, now - from >= Self.on, end - now >= Self.end { return true }
        // Back at the very top there is no further to go, however short the way was.
        if !down, hidden, from - now >= Self.back || now <= top && from > now { return false }
        return nil
    }

    /// The page has come to rest: the next movement is measured from there.
    public mutating func rested() { last = nil }
}
