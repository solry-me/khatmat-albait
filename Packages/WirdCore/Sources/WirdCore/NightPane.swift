import Foundation

/// A clear card at night (`FrostedCard`), over a painting's ground. It lets the hour's colour through and catches its
/// light: a cool side and a warm one, as the ground has (`GroundLight`), so that it is still glass where the ground has gone
/// black. What is behind it is deepened only as far as the small text needs, in the ground's own colour. (One grey smoke
/// for every hour made each card the same flat brown: the owner, 25 Dec 2026, "they don't match our other cards with the
/// glassy look".)
public struct NightPane: Equatable, Sendable {
    /// Laid over what is behind, and how much of it.
    public let smoke: Tone, share: Double
    /// The light on it, from the left and from the right of the screen.
    public let left: Tone, right: Tone

    /// How strongly that light lies at the pane's two sides and in its middle, and the white along its top.
    public static let side = 0.15, middle = 0.055, sheen = 0.07

    /// `ground`: the colours it can stand over; `strength`: how much of the pools lies on them (`GroundPools`).
    public init(ground: [Tone], pools: (left: Tone, right: Tone), strength: Double) {
        let ground = ground.isEmpty ? [pools.left] : ground
        let smoke = ground[ground.count / 2].faded(to: Tone(hex: 0x000000), 0.8)
        let left = Self.light(pools.left), right = Self.light(pools.right)
        // Each side's light falls where that side's pool lies.
        let behind = ground.flatMap { [($0, left), ($0, right), ($0.faded(to: pools.left, strength), left), ($0.faded(to: pools.right, strength), right)] }
        // Never less than keeps the words whole over a lit window, scrolled over the house itself.
        var share = 0.18
        while share < 0.86, behind.contains(where: { Self.reads($0.0, smoke, share, $0.1) < 4.6 }) {
            share += 0.02
        }
        (self.smoke, self.share, self.left, self.right) = (smoke, share, left, right)
    }

    public static func over(_ painting: GroundTone.Painting, at moment: SkyMoment) -> NightPane {
        NightPane(ground: GroundTone.ground(painting, at: moment), pools: GroundLight.pools(painting, at: moment),
                  strength: painting == .majlis ? 0.6 : 0.8)
    }

    /// What the eye sees where the pane, lit by `light` at its brightest, stands over `behind`.
    static func seen(_ behind: Tone, _ smoke: Tone, _ share: Double, _ light: Tone) -> Tone {
        behind.faded(to: smoke, share).faded(to: light, side * 0.9).faded(to: Tone(hex: 0xFFFFFF), sheen * 0.8)
    }

    /// The contrast there of the small grey text (`Palette.ink2` at night).
    static func reads(_ behind: Tone, _ smoke: Tone, _ share: Double, _ light: Tone) -> Double {
        (Tone(hex: 0xD6CFC5).luminance + 0.05) / (seen(behind, smoke, share, light).luminance + 0.05)
    }

    /// A pool's own colour, as bright as light is and half gone to white.
    private static func light(_ tone: Tone) -> Tone {
        let most = max(tone.red, tone.green, tone.blue, 0.01)
        return Tone(red: tone.red / most, green: tone.green / most, blue: tone.blue / most).faded(to: Tone(hex: 0xFFFFFF), 0.45)
    }
}

extension Tone {
    /// As WCAG has it, 0 to 1.
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
