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

    /// How far it is once the finger has moved by `moved`, having taken hold of it `caught` points past its end. Further
    /// out it gives as little as it would have there; back, it comes with the finger. (Kept to the curve that way too, a
    /// page caught far out in its bounce stood almost still under a finger pushing it back.)
    public static func page(caught: Double, moved: Double) -> Double {
        guard moved > 0 else { return caught + moved }
        // Thrown past where a finger can bring it, it goes on from about there.
        let near = min(max(caught, 0), limit * 0.9), finger = (1 / (1 - near / limit) - 1) * limit / start
        return caught + page(finger: finger + moved) - near
    }
}
