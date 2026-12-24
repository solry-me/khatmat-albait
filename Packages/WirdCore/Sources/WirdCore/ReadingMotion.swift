/// When the mushaf's card and the tab bar step aside, as in a book app: reading on (scrolling down) sends them
/// away, scrolling back a little brings them back. A verse marked or the bounce at an end does neither (owner, 23 Dec
/// 2026, of a bar that hid after a verse: "the tab hiding is very inconsistent").
///
/// They leave only once words have filled the card's place, and are back before it empties: at the top of a page
/// there was a black gap where the card had been (owner, 24 Dec 2026: "the card and tab should still be shown").
public struct ReadingMotion: Equatable, Sendable {
    /// How far a finger reads on before they go, and back before they return: a little more, so a hand that wavers
    /// doesn't call them.
    static let on = 36.0, back = 56.0
    /// Not this close to the end: the foot of a page has a pull of its own, and moving the bar under it would turn it.
    static let end = 90.0
    /// How much of the card's place may stand empty before they return: less than the gap over the first line.
    static let gap = 24.0

    private var last: Double?
    private var from = 0.0
    private var down = false

    public init() {}

    /// Whether words fill the card's place, `room` points tall over the page's top: without that they never go.
    public static func filled(at y: Double, top: Double, room: Double) -> Bool { y >= top + room - gap }

    /// The page is at `y` between `top` and `end` (its places of rest), moved by a finger or the glide it left.
    /// - Returns: true to send them away, false to bring them back, nil to leave them.
    public mutating func moved(to y: Double, top: Double, end: Double, room: Double, hidden: Bool) -> Bool? {
        // Past either end the page only bounces.
        let now = min(max(y, top), max(top, end))
        if hidden, !Self.filled(at: now, top: top, room: room) { last = now; from = now; return false }
        // The page shrank and now ends above where it was: it settles higher up by itself.
        if let last, last > max(top, end) { self.last = nil }
        guard let last else { self.last = now; from = now; return nil }
        if now != last, (now > last) != down { down = now > last; from = last }
        self.last = now
        if down, !hidden, now - from >= Self.on, now >= top + room, end - now >= Self.end { return true }
        if !down, hidden, from - now >= Self.back { return false }
        return nil
    }

    /// The page has come to rest: the next movement is measured from there.
    public mutating func rested() { if let last { from = last } }

    /// The page stands at `y` and no hand moved it there: a verse was marked and the list closed up under it, or the app
    /// went somewhere. That isn't reading; the next movement is measured from here. (Measured from the first step a
    /// finger was seen to make, a busy phone's one large step counted for nothing.)
    public mutating func placed(at y: Double, top: Double, end: Double) {
        let now = min(max(y, top), max(top, end))
        last = now
        from = now
    }
}
