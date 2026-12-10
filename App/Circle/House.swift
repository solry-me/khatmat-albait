import SwiftUI
import WirdCore

// The family house: a painting of the house front in the light of the hour (gpt-image,
// design/illustrations/gpt-brief-v4-house.md) with one painted window per juz placed on its wall.
// Everything that moves is the UI on top of the art: the lights come on one window after another,
// a window lights up when its juz is read, a family member's windows can be picked out, and the
// stars twinkle at night. Nothing here is drawn as an illustration in code.

extension SkyPhase {
    /// The painted house front for this hour (`house-<phase>`).
    var house: String { "house-\(rawValue)" }
    /// Text drawn straight on the sky.
    var onSky: Color { isDark ? Palette.onNight : Palette.onAccent }
    /// The family's dedication line on the sky.
    var dedication: Color { isDark ? Color(hex: 0xFFC98A) : Color(hex: 0xA8391C) }
    /// How strongly lit windows glow (stronger in the dark).
    var windowGlow: Double { self == .night ? 1 : isDark ? 0.8 : 0.5 }
    /// At night everything that isn't lit stands in the same cool moonlight as Home's Isha house
    /// (the painted shutters and door are daylit cut-outs); only windows whose juz is read are warm.
    var moonlight: Color { self == .night ? Color(hex: 0x98A2B6) : .white }
    /// The very top of the painting's sky, which fills the space when the page is pulled down.
    var houseSkyTop: Color {
        switch self {
        case .dawn: return Color(hex: 0x2C3C9C)
        case .day: return Color(hex: 0x9BBFF7)
        case .golden: return Color(hex: 0xF7BE6B)
        case .sunset: return Color(hex: 0x46027D)
        case .night: return Color(hex: 0x12192F)
        }
    }
}

/// Where things sit. The house is a tall Najdi house: the Today painting's wall and roofline (2:3,
/// drawn at full width: sky to ~35% of its height, roofline and beam ends to ~46%), then five floors
/// of six windows, then the ground floor with the Today door. Below the painting the wall carries on
/// (its lower part, mirrored at the seam) for as long as the house needs.
enum HouseLayout {
    static let skyEnd: CGFloat = 0.35
    static func painting(_ width: CGFloat) -> CGFloat { width * 1.5 }
    /// The top floor of windows starts just under the beam ends.
    static func gridTop(_ width: CGFloat) -> CGFloat { painting(width) * 0.47 }
    static func gridHeight(window h: CGFloat) -> CGFloat { 5 * (h + 18) + 4 * 6 }
    /// The front door (the Today door) is about three windows tall.
    static func doorHeight(window h: CGFloat) -> CGFloat { h * 3.1 }
    static func doorTop(width: CGFloat, window h: CGFloat) -> CGFloat { gridTop(width) + gridHeight(window: h) + 8 }
    /// The whole house, down to the base line the door stands on.
    static func height(width: CGFloat, window h: CGFloat) -> CGFloat {
        doorTop(width: width, window: h) + doorHeight(window: h)
    }
}

/// The house's front door: the Today door itself (cut from the Today painting of the same hour),
/// open once today's reading is done, as on Today.
struct HouseDoor: View {
    let phase: SkyPhase
    let open: Bool
    let height: CGFloat

    var body: some View {
        Image("housedoor-\(phase.rawValue)-\(open ? "open" : "closed")")
            .resizable()
            .scaledToFit()
            .colorMultiply(open ? .white : phase.moonlight)
            .frame(height: height)
            .id(open)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.6), value: open)
            .accessibilityHidden(true)
    }
}

/// The painting at full width, its wall continued below it; the sky stretches when the page is
/// pulled down.
struct HousePainting: View {
    let phase: SkyPhase
    var live = true

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let p = HouseLayout.painting(w)
            let pull = live ? max(0, g.frame(in: .scrollView).minY) : 0
            ZStack(alignment: .top) {
                phase.houseSkyTop
                VStack(spacing: 0) {
                    Image(phase.house).resizable().frame(width: w, height: p)
                    Image(phase.house).resizable().frame(width: w, height: p)
                        .scaleEffect(x: 1, y: -1)
                }
                .padding(.top, pull)
                if live && phase.hasStars {
                    StarField(dawn: phase == .dawn)
                        .frame(width: w, height: p * HouseLayout.skyEnd * 0.9)
                        .padding(.top, pull)
                }
            }
            .frame(width: w, height: g.size.height + pull, alignment: .top)
            .clipped()
            .offset(y: -pull)
            .id(phase)
            .transition(.opacity)
        }
        .accessibilityHidden(true)
    }
}

/// The 30 windows, five floors of six. The house fills from the ground up: juz 1–6 on the lowest
/// floor (juz 1 on the right), juz 25–30 at the top. The first time the house opens the lights come
/// on from the bottom floor upward; picked-out windows stand forward and the rest dim.
struct WindowGrid: View {
    let circle: ReadingCircle
    let myID: String
    let phase: SkyPhase
    var highlight: String? = nil
    var windowHeight: CGFloat = 54
    var live = true
    var select: (JuzSlot) -> Void = { _ in }

    @State private var lightsOn = false
    @State private var firstLight = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 6) {
            ForEach(floorsTopDown, id: \.id) { slot in
                let idx = circle.members.firstIndex { $0.id == slot.memberID }
                WindowCell(slot: slot,
                           owner: idx.map { circle.members[$0] }, ownerIndex: idx ?? 0,
                           mine: slot.memberID == myID,
                           lit: slot.done && (lightsOn || !live),
                           dimmed: highlight != nil && slot.memberID != highlight,
                           glow: phase.windowGlow, moonlight: phase.moonlight, height: windowHeight) { select(slot) }
                    .animation(.easeOut(duration: 0.45).delay(firstLight ? 0.15 + Double(slot.juz - 1) * 0.04 : 0.25),
                               value: slot.done && lightsOn)
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: highlight)
            }
        }
        .onAppear {
            guard !lightsOn else { return }
            if reduceMotion || !live { lightsOn = true; firstLight = false; return }
            DispatchQueue.main.async { lightsOn = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { firstLight = false }
        }
    }

    /// The grid lays out from the top, so the floors go in top floor first.
    private var floorsTopDown: [JuzSlot] {
        let sorted = circle.khatmah.sorted { $0.juz < $1.juz }
        return stride(from: 24, through: 0, by: -6).flatMap { start in
            start < sorted.count ? Array(sorted[start..<min(start + 6, sorted.count)]) : []
        }
    }
}

/// One painted window (shutters closed, or open and lit) with its juz number on a small plaque
/// and the owner's picture on the corner. My unread windows carry a saffron ring.
struct WindowCell: View {
    let slot: JuzSlot
    let owner: CircleMember?
    let ownerIndex: Int
    let mine: Bool
    let lit: Bool
    var dimmed = false
    var glow: Double = 0.6
    var moonlight: Color = .white
    var height: CGFloat = 54
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: -6) {
                ZStack {
                    Image(Art.windowDark).resizable().scaledToFit()
                        .colorMultiply(moonlight)
                    Image(Art.windowLit).resizable().scaledToFit()
                        .opacity(lit ? 1 : 0)
                        .shadow(color: Color(hex: 0xFFC94D).opacity(lit ? 0.9 * glow : 0), radius: 10 * glow)
                }
                .frame(height: height)
                Text(slot.juz.ar)
                    .font(Typo.display(height > 46 ? 10.5 : 8.5))
                    .foregroundStyle(Palette.onAccent)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(lit ? Color(hex: 0xFFE7A3) : Color(hex: 0xFFF6E3)))
                    .overlay(Capsule().strokeBorder(Palette.edge, lineWidth: 1.5))
            }
            .overlay(alignment: .topTrailing) {
                if let owner {
                    Avatar(name: owner.name, colorIndex: ownerIndex, kind: owner.avatar.flatMap(AvatarKind.init(rawValue:)),
                           size: height > 46 ? 17 : 13, ring: nil)
                        .offset(x: -2, y: -2)
                }
            }
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity)
            .background {
                if mine && !slot.done {
                    // Saffron ring with ink edges: it reads on every wall, from pale sand to night.
                    let ring = RoundedRectangle(cornerRadius: 12, style: .continuous)
                    ring.strokeBorder(Palette.edge, lineWidth: 5)
                        .overlay(ring.inset(by: 1.5).strokeBorder(Palette.saffron, lineWidth: 2))
                        .padding(.horizontal, 3)
                }
            }
            .opacity(dimmed ? 0.3 : 1)
            .saturation(dimmed ? 0.4 : 1)
            .scaleEffect(dimmed ? 0.94 : 1)
        }
        .buttonStyle(WindowPressStyle())
        .accessibilityLabel(Copy.Reader.juz(slot.juz))
        .accessibilityValue(slot.done ? Copy.Circle.legendRead : (owner?.name ?? Copy.Circle.legendFree))
    }
}

private struct WindowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// What the windows mean, in one quiet line.
struct HouseLegend: View {
    var body: some View {
        HStack(spacing: 14) {
            item(Art.windowLit, Copy.Circle.legendRead)
            item(Art.windowDark, Copy.Circle.legendMine, ring: true)
            item(Art.windowDark, Copy.Circle.legendOthers)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func item(_ image: String, _ label: String, ring: Bool = false) -> some View {
        HStack(spacing: 5) {
            Image(image).resizable().scaledToFit().frame(height: 20)
                .padding(2)
                .overlay {
                    if ring {
                        let r = RoundedRectangle(cornerRadius: 5)
                        r.strokeBorder(Palette.edge, lineWidth: 4)
                            .overlay(r.inset(by: 1).strokeBorder(Palette.saffron, lineWidth: 2))
                    }
                }
            Text(label).font(Typo.small).foregroundStyle(Palette.ink2)
        }
    }
}
