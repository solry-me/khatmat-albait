import SwiftUI
import WirdCore

// The family house, drawn in code in the v3 sticker style (crisp 2pt ink outlines, flat fills) so
// every part can move: the sky follows the hour like Today, the lights come on one by one when
// the house opens, and a window's shutters swing open when its juz is read.

// MARK: Colours of the hour

extension SkyPhase {
    /// Sky gradient, top to horizon (sampled from the Today paintings so both screens agree).
    var skyColors: [Color] {
        switch self {
        case .dawn: return [Color(hex: 0x2F40A1), Color(hex: 0x7269CD), Color(hex: 0xCE88C3), Color(hex: 0xF6A99A)]
        case .day: return [Color(hex: 0x8FBAF5), Color(hex: 0xB1CCF8), Color(hex: 0xDCE6F4)]
        case .golden: return [Color(hex: 0xF5B862), Color(hex: 0xFECD82), Color(hex: 0xFFE2AA)]
        case .sunset: return [Color(hex: 0x4C0280), Color(hex: 0xA50F91), Color(hex: 0xEB376E), Color(hex: 0xFC7A4A)]
        case .night: return [Color(hex: 0x0E1428), Color(hex: 0x151C36), Color(hex: 0x222B4D)]
        }
    }

    /// Mud-plaster facade in this light.
    var wall: Color {
        switch self {
        case .dawn: return Color(hex: 0x7C7EAA)
        case .day: return Color(hex: 0xEDB676)
        case .golden: return Color(hex: 0xE89E4A)
        case .sunset: return Color(hex: 0xE5813A)
        case .night: return Color(hex: 0x6E4C3A)
        }
    }

    /// Text drawn straight on the sky.
    var onSky: Color { isDark ? Palette.onNight : Palette.onAccent }
    /// The family's dedication line on the sky.
    var dedication: Color { isDark ? Color(hex: 0xFFC98A) : Color(hex: 0xA8391C) }
    /// How strongly lit windows glow (stronger in the dark).
    var windowGlow: Double { self == .night ? 1 : isDark ? 0.8 : 0.45 }
}

// MARK: Shapes

/// A Najdi window outline: straight sides under a gabled top.
struct GableShape: Shape {
    var gable: CGFloat = 0.3

    func path(in r: CGRect) -> Path {
        var p = Path()
        let shoulder = r.minY + r.height * gable
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: shoulder))
        p.addLine(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: shoulder))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// The roofline: a row of stepped Najdi merlons along the top of the wall. `closed` fills down to
/// the bottom of the rect; open is just the silhouette, for the ink outline.
struct ParapetShape: Shape {
    var merlons = 9
    var closed = true

    func path(in r: CGRect) -> Path {
        var p = Path()
        let base = r.maxY
        let m = r.width / CGFloat(merlons)
        let rise = r.height
        let step = rise / 3
        p.move(to: CGPoint(x: r.minX - 4, y: base))
        for i in 0..<merlons {
            let x0 = r.minX + CGFloat(i) * m + m * 0.12
            let x1 = r.minX + CGFloat(i + 1) * m - m * 0.12
            let d = (x1 - x0) * 0.17
            let pts: [CGPoint] = [
                CGPoint(x: x0, y: base), CGPoint(x: x0, y: base - step),
                CGPoint(x: x0 + d, y: base - step), CGPoint(x: x0 + d, y: base - 2 * step),
                CGPoint(x: x0 + 2 * d, y: base - 2 * step), CGPoint(x: x0 + 2 * d, y: base - rise),
                CGPoint(x: x1 - 2 * d, y: base - rise), CGPoint(x: x1 - 2 * d, y: base - 2 * step),
                CGPoint(x: x1 - d, y: base - 2 * step), CGPoint(x: x1 - d, y: base - step),
                CGPoint(x: x1, y: base - step), CGPoint(x: x1, y: base),
            ]
            for pt in pts { p.addLine(to: pt) }
        }
        p.addLine(to: CGPoint(x: r.maxX + 4, y: base))
        if closed {
            p.addLine(to: CGPoint(x: r.maxX + 4, y: base + 4))
            p.addLine(to: CGPoint(x: r.minX - 4, y: base + 4))
            p.closeSubpath()
        }
        return p
    }
}

/// A flat sticker cloud.
struct CloudShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let h = r.height
        p.addRoundedRect(in: CGRect(x: r.minX, y: r.minY + h * 0.45, width: r.width, height: h * 0.55),
                         cornerSize: CGSize(width: h * 0.27, height: h * 0.27))
        p.addEllipse(in: CGRect(x: r.minX + r.width * 0.16, y: r.minY + h * 0.18, width: h * 0.62, height: h * 0.62))
        p.addEllipse(in: CGRect(x: r.minX + r.width * 0.4, y: r.minY, width: h * 0.82, height: h * 0.82))
        return p
    }
}

// MARK: Window

/// One painted Najdi window: wooden frame, a Sadu-woven transom under the gable, and two blue
/// shutters. When `lit`, the shutters swing open on their hinges and warm light fills the room.
struct HouseWindow: View {
    let lit: Bool
    var width: CGFloat = 32
    var glow: Double = 0.6

    var body: some View {
        let h = width * 1.34
        let t = width * 0.12                       // frame thickness
        let inner = CGRect(x: t, y: t, width: width - 2 * t, height: h - 2 * t)
        let shoulder = inner.minY + inner.height * 0.3
        let opening = CGRect(x: inner.minX, y: shoulder, width: inner.width, height: inner.maxY - shoulder)

        ZStack(alignment: .topLeading) {
            if lit && glow > 0 {
                RadialGradient(colors: [Color(hex: 0xFFC94D, alpha: 0.6 * glow), Color(hex: 0xFFB224, alpha: 0.18 * glow), .clear],
                               center: .center, startRadius: 1, endRadius: width * 1.05)
                    .frame(width: width * 2.4, height: h * 1.9)
                    .offset(x: -width * 0.7, y: -h * 0.45)
                    .allowsHitTesting(false)
            }
            Canvas { ctx, _ in
                let outer = GableShape().path(in: CGRect(x: 0, y: 0, width: width, height: h))
                ctx.fill(outer, with: .color(Color(hex: 0x8A5A3B)))
                // The room behind the shutters.
                let room = Path(opening)
                if lit {
                    ctx.fill(room, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE7A3), Color(hex: 0xFFB224)]),
                                                         startPoint: CGPoint(x: 0, y: opening.minY), endPoint: CGPoint(x: 0, y: opening.maxY)))
                } else {
                    ctx.fill(room, with: .color(Color(hex: 0x2A2238)))
                }
                // Transom: cream with a row of red Sadu triangles.
                var transom = Path()
                transom.move(to: CGPoint(x: inner.minX, y: shoulder))
                transom.addLine(to: CGPoint(x: inner.midX, y: inner.minY + 0.4))
                transom.addLine(to: CGPoint(x: inner.maxX, y: shoulder))
                transom.closeSubpath()
                ctx.fill(transom, with: .color(Color(hex: 0xFFF1D6)))
                let n = 4
                let tw = inner.width / CGFloat(n)
                let th = min(tw * 0.9, (shoulder - inner.minY) * 0.55)
                var tri = Path()
                for i in 0..<n {
                    let x = inner.minX + CGFloat(i) * tw
                    tri.move(to: CGPoint(x: x, y: shoulder))
                    tri.addLine(to: CGPoint(x: x + tw / 2, y: shoulder - th))
                    tri.addLine(to: CGPoint(x: x + tw, y: shoulder))
                    tri.closeSubpath()
                }
                ctx.fill(tri, with: .color(Color(hex: 0xE4572E)))
                var sill = Path()
                sill.move(to: CGPoint(x: inner.minX, y: shoulder))
                sill.addLine(to: CGPoint(x: inner.maxX, y: shoulder))
                ctx.stroke(sill, with: .color(Color(hex: 0x141414)), lineWidth: 1.2)
            }
            .frame(width: width, height: h)

            // Shutters, hinged on the outer edges of the opening.
            HStack(spacing: 0) {
                shutter(open: lit, hinge: .leading, angle: -78)
                shutter(open: lit, hinge: .trailing, angle: 78)
            }
            .frame(width: opening.width, height: opening.height)
            .offset(x: opening.minX, y: opening.minY)

            GableShape()
                .stroke(Color(hex: 0x141414), style: StrokeStyle(lineWidth: max(1.5, width / 16), lineJoin: .round))
                .frame(width: width, height: h)
        }
        .frame(width: width, height: h, alignment: .topLeading)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func shutter(open: Bool, hinge: UnitPoint, angle: Double) -> some View {
        ZStack {
            Rectangle().fill(Color(hex: 0x2F6DB5))
            // Two plank lines and a small brass knob.
            VStack(spacing: 0) {
                Spacer()
                Rectangle().fill(Color(hex: 0x141414).opacity(0.35)).frame(height: 0.8)
                Spacer()
                Rectangle().fill(Color(hex: 0x141414).opacity(0.35)).frame(height: 0.8)
                Spacer()
            }
            Circle().fill(Color(hex: 0xFFB224)).frame(width: width * 0.08, height: width * 0.08)
                .frame(maxWidth: .infinity, alignment: hinge == .leading ? .trailing : .leading)
                .padding(.horizontal, width * 0.05)
        }
        .overlay(Rectangle().stroke(Color(hex: 0x141414), lineWidth: 1))
        .rotation3DEffect(.degrees(open ? angle : 0), axis: (x: 0, y: 1, z: 0), anchor: hinge, perspective: 0.5)
    }
}

// MARK: Sky

/// The sky over the house in the light of the hour: gradient, stars at night and dawn, the moon,
/// the sun (low and half-set at Maghrib) and slow clouds by day.
struct HouseSky: View {
    let phase: SkyPhase
    /// Off for the shareable card (ImageRenderer takes one frame).
    var live = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: phase.skyColors, startPoint: .top, endPoint: .bottom)
                if phase.hasStars {
                    if live { StarField(dawn: phase == .dawn) } else { StaticStars() }
                }
                celestial(w: w, h: h)
                if phase == .day || phase == .golden {
                    clouds(w: w, h: h)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func celestial(w: CGFloat, h: CGFloat) -> some View {
        switch phase {
        case .night:
            StickerIcon(name: "icon-crescent", fallback: "moon.fill", size: 50)
                .position(x: w * 0.16, y: h * 0.64)
        case .dawn:
            StickerIcon(name: "icon-crescent", fallback: "moon.fill", size: 34)
                .opacity(0.75)
                .position(x: w * 0.14, y: h * 0.62)
        case .day:
            sun(diameter: 46, color: Color(hex: 0xFFD23F)).position(x: w * 0.17, y: h * 0.66)
        case .golden:
            sun(diameter: 56, color: Color(hex: 0xFFB224)).position(x: w * 0.2, y: h * 0.78)
        case .sunset:
            // Half sunk behind the roofline (which stands on the bottom of the sky).
            sun(diameter: 92, color: Color(hex: 0xFF8A3D)).position(x: w * 0.22, y: h - 6)
        }
    }

    private func sun(diameter: CGFloat, color: Color) -> some View {
        ZStack {
            Circle().fill(color.opacity(0.35)).frame(width: diameter * 1.6, height: diameter * 1.6).blur(radius: 10)
            Circle().fill(color)
                .overlay(Circle().stroke(Color(hex: 0x141414), lineWidth: 2))
                .overlay(alignment: .topLeading) {
                    Circle().fill(.white.opacity(0.7)).frame(width: diameter * 0.16, height: diameter * 0.16)
                        .offset(x: diameter * 0.2, y: diameter * 0.2)
                }
                .frame(width: diameter, height: diameter)
        }
    }

    private func clouds(w: CGFloat, h: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !live || reduceMotion)) { context in
            let t = live && !reduceMotion ? context.date.timeIntervalSinceReferenceDate : 0
            let span = w + 160
            ZStack(alignment: .topLeading) {
                cloud(width: 78).offset(x: CGFloat((t * 5 + 40).truncatingRemainder(dividingBy: Double(span))) - 80, y: h * 0.3)
                cloud(width: 56).offset(x: CGFloat((t * 3.2 + Double(span) * 0.6).truncatingRemainder(dividingBy: Double(span))) - 80, y: h * 0.62)
            }
        }
        .allowsHitTesting(false)
    }

    private func cloud(width: CGFloat) -> some View {
        CloudShape()
            .fill(Color.white.opacity(phase == .golden ? 0.85 : 0.95))
            .overlay(CloudShape().stroke(Color(hex: 0x141414), lineWidth: 2))
            .frame(width: width, height: width * 0.48)
    }
}

/// Stars for still images (no TimelineView).
private struct StaticStars: View {
    var body: some View {
        Canvas { ctx, size in
            for i in 0..<26 {
                let x = CGFloat((i * 73 + 17) % 100) / 100
                let y = CGFloat((i * 41 + 7) % 100) / 100
                let r = CGFloat(0.8 + Double((i * 29) % 10) / 7)
                ctx.fill(Path(ellipseIn: CGRect(x: x * size.width - r, y: y * size.height - r, width: r * 2, height: r * 2)),
                         with: .color(.white.opacity(0.75)))
            }
        }
    }
}

// MARK: Facade

/// The house front: parapet, a band of triangular vents, then one window per juz (6 across,
/// juz 1 top right). Windows of the highlighted member stand out; the rest dim.
struct HouseFacade: View {
    let circle: ReadingCircle
    let myID: String
    let phase: SkyPhase
    var highlight: String? = nil
    var compact = false
    var live = true
    var select: (JuzSlot) -> Void = { _ in }

    /// The roofline stands on the bottom of the sky above it (callers overlap it by this much).
    static func parapetHeight(compact: Bool) -> CGFloat { compact ? 16 : 24 }

    @State private var lightsOn = false
    /// The first time the house opens, the lights come on one window after another.
    @State private var firstLight = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let windowWidth: CGFloat = compact ? 26 : 32
        VStack(spacing: 0) {
            // Roofline, standing on the sky.
            ZStack {
                ParapetShape().fill(phase.wall)
                ParapetShape(closed: false).stroke(Palette.edge, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            }
            .frame(height: Self.parapetHeight(compact: compact))

            VStack(spacing: 0) {
                vents.frame(height: compact ? 18 : 26)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: compact ? 6 : 8) {
                    ForEach(Array(circle.khatmah.enumerated()), id: \.element.id) { i, slot in
                        let idx = circle.members.firstIndex { $0.id == slot.memberID }
                        WindowCell(slot: slot,
                                   owner: idx.map { circle.members[$0] }, ownerIndex: idx ?? 0,
                                   mine: slot.memberID == myID,
                                   lit: slot.done && (lightsOn || !live),
                                   dimmed: highlight != nil && slot.memberID != highlight,
                                   phase: phase, width: windowWidth, compact: compact) { select(slot) }
                            .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(firstLight ? 0.2 + Double(i) * 0.035 : 0.25),
                                       value: slot.done && lightsOn)
                            .animation(.easeInOut(duration: 0.25), value: highlight)
                    }
                }
                .padding(.horizontal, compact ? 12 : 22)
            }
            .padding(.bottom, compact ? 14 : 52)
            .background {
                phase.wall.overlay {
                    Image(Art.wallPlaster).resizable().scaledToFill()
                        .saturation(0).opacity(0.3).blendMode(.multiply)
                }
                .clipped()
            }
        }
        .onAppear {
            guard !lightsOn else { return }
            if reduceMotion || !live { lightsOn = true; firstLight = false; return }
            DispatchQueue.main.async { lightsOn = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { firstLight = false }
        }
    }

    /// Najdi triangular vents (three small holes in a triangle) across the band under the roof.
    private var vents: some View {
        Canvas { ctx, size in
            let groups = compact ? 3 : 4
            let s: CGFloat = compact ? 4.5 : 6
            for g in 0..<groups {
                let cx = size.width * (CGFloat(g) + 0.5) / CGFloat(groups)
                let cy = size.height * 0.5
                for (dx, dy) in [(0.0, -0.9), (-1.0, 0.75), (1.0, 0.75)] {
                    let x = cx + CGFloat(dx) * s * 1.15, y = cy + CGFloat(dy) * s
                    var tri = Path()
                    tri.move(to: CGPoint(x: x - s / 2, y: y + s / 2))
                    tri.addLine(to: CGPoint(x: x, y: y - s / 2))
                    tri.addLine(to: CGPoint(x: x + s / 2, y: y + s / 2))
                    tri.closeSubpath()
                    ctx.fill(tri, with: .color(Color(hex: 0x141414).opacity(0.78)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A window with its juz number on a sill plaque and the owner's avatar on the corner. My unread
/// windows carry a marigold ring.
struct WindowCell: View {
    let slot: JuzSlot
    let owner: CircleMember?
    let ownerIndex: Int
    let mine: Bool
    let lit: Bool
    var dimmed = false
    let phase: SkyPhase
    var width: CGFloat = 32
    var compact = false
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: -5) {
                HouseWindow(lit: lit, width: width, glow: phase.windowGlow)
                Text(slot.juz.ar)
                    .font(Typo.display(compact ? 8.5 : 10.5))
                    .foregroundStyle(Palette.onAccent)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(lit ? Color(hex: 0xFFE7A3) : Color(hex: 0xFFF6E3)))
                    .overlay(Capsule().stroke(Palette.edge, lineWidth: 1.5))
            }
            .overlay(alignment: .topTrailing) {
                if let owner {
                    Avatar(name: owner.name, colorIndex: ownerIndex, kind: owner.avatar.flatMap(AvatarKind.init(rawValue:)),
                           size: compact ? 12 : 16, ring: nil)
                        .offset(x: compact ? 5 : 8, y: -3)
                }
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .background {
                if mine && !slot.done {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Palette.saffron, style: StrokeStyle(lineWidth: 2.5, dash: [5, 3]))
                        .padding(.horizontal, 2)
                }
            }
            .opacity(dimmed ? 0.28 : 1)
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
        HStack(spacing: 16) {
            item(lit: true, Copy.Circle.legendRead)
            item(lit: false, Copy.Circle.legendMine, ring: true)
            item(lit: false, Copy.Circle.legendOthers)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func item(lit: Bool, _ label: String, ring: Bool = false) -> some View {
        HStack(spacing: 6) {
            HouseWindow(lit: lit, width: 14, glow: 0)
                .padding(3)
                .overlay {
                    if ring {
                        RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.saffron, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                    }
                }
            Text(label).font(Typo.small).foregroundStyle(Palette.ink2)
        }
    }
}
