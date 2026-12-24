/// How a page pulled past its end gives way: as iOS has it, a little over half as far as the finger to begin with, then
/// less and less, and never the other way. Worked out from the finger alone (owner, 25 Dec 2026: "it should like slow you
/// down not make you rebound": worked out from where the page had been left a moment before, it was taken a little off
/// at every step, and the page came back up under a finger still going down).
public enum PullResistance {
    /// What it comes ever closer to and never reaches: about as much as there is anything to see.
    public static let limit = 150.0
    private static let start = 0.55

    /// How far the page is, `finger` points past its end.
    public static func page(finger: Double) -> Double {
        guard finger > 0 else { return finger }
        return limit * (1 - 1 / (finger * start / limit + 1))
    }

    /// How far a finger would have gone to have the page there: for one that takes hold of it on its way back.
    public static func finger(page: Double) -> Double {
        guard page > 0 else { return page }
        let page = min(page, limit * 0.98)
        return (1 / (1 - page / limit) - 1) * limit / start
    }
}
