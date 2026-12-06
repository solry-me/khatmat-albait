import SwiftUI

// The app's own tab bar: a matte paper tray with an ink outline and a hard edge (like the sticker
// cards), floating above the home indicator. The selected tab is a raised saffron step. It replaces
// the system bar, whose iOS 26 Liquid Glass look clashes with the flat, tactile «نجد» language.

enum AppTab: Hashable, CaseIterable, Identifiable {
    case today, mushaf, circle
    var id: Self { self }

    var title: String {
        switch self {
        case .today: return Copy.Home.title
        case .mushaf: return Copy.Reader.tab
        case .circle: return Copy.Circle.title
        }
    }

    var glyph: NajdGlyph.Kind {
        switch self {
        case .today: return .today
        case .mushaf: return .mushaf
        case .circle: return .house
        }
    }
}

/// Three labelled tabs. The mushaf, the app's main action, is a raised saffron disc that rises out
/// of the tray; اليوم and حلقتي sit on either side. Settings live behind a button on اليوم.
struct NajdTabBar: View {
    @Binding var selection: AppTab
    @Namespace private var ns

    /// Room the tray needs above the bottom safe area, used to inset each tab's content.
    static let reserved: CGFloat = 84

    var body: some View {
        HStack(spacing: 0) {
            sideTab(.today)
            mushafDisc
            sideTab(.circle)
        }
        .padding(.horizontal, 6)
        .frame(height: 62)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Palette.card))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Palette.edge.opacity(0.85)).offset(y: 3))
        .padding(.horizontal, 30)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func select(_ tab: AppTab) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { selection = tab }
    }

    private func sideTab(_ tab: AppTab) -> some View {
        let on = selection == tab
        return Button { select(tab) } label: {
            VStack(spacing: 1) {
                NajdGlyph(kind: tab.glyph, filled: on)
                    .frame(width: 26, height: 24)
                Text(tab.title)
                    .font(on ? Typo.smallBold : Typo.small)
                    .lineLimit(1)
            }
            .foregroundStyle(on ? Palette.edge : Palette.ink2)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background {
                if on {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.edge.opacity(0.85)).offset(y: 2.5)
                        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.saffronSoft)
                        RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5)
                    }
                    .padding(.bottom, 2.5)
                    .matchedGeometryEffect(id: "selected", in: ns)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private var mushafDisc: some View {
        let on = selection == .mushaf
        return Button { select(.mushaf) } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle().fill(Palette.edge).offset(y: 3.5)
                    Circle().fill(Palette.saffron)
                    Circle().stroke(Palette.edge, lineWidth: 1.6)
                    NajdGlyph(kind: .mushaf, filled: true)
                        .frame(width: 30, height: 28)
                        .foregroundStyle(Palette.edge)
                }
                .frame(width: 60, height: 60)
                .padding(.bottom, 3.5)
                Text(AppTab.mushaf.title)
                    .font(on ? Typo.smallBold : Typo.small)
                    .foregroundStyle(on ? Palette.ink : Palette.ink2)
            }
            .offset(y: -15)
        }
        .buttonStyle(DiscPressStyle())
        .frame(width: 92)
        .accessibilityLabel(AppTab.mushaf.title)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}

private struct DiscPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .medium), trigger: configuration.isPressed) { _, new in new }
    }
}

/// Small round paper button with the hard edge (header actions such as settings).
struct RoundStepButton: View {
    let glyph: NajdGlyph.Kind
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            NajdGlyph(kind: glyph, filled: false)
                .frame(width: 20, height: 20)
                .foregroundStyle(Palette.ink)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Palette.card))
                .overlay(Circle().stroke(Palette.edge.opacity(0.85), lineWidth: 1.4))
        }
        .buttonStyle(StepButtonStyle(radius: 19, lift: 2.5))
        .accessibilityLabel(label)
    }
}

/// Matte fade behind the floating tray so content dissolves into the page instead of showing
/// through around the bar.
struct TabBarFade: View {
    var color: Color
    var body: some View {
        LinearGradient(colors: [color.opacity(0), color.opacity(0.92), color],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: NajdTabBar.reserved + 40)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

extension View {
    /// Leaves room under a tab's content for the floating tray.
    func tabBarInset() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: NajdTabBar.reserved) }
    }
}

// MARK: Glyphs

/// Hand-drawn icons in the «نجد» vocabulary, on a 24×24 grid. Outlined when idle; filled with
/// cream when selected.
struct NajdGlyph: View {
    enum Kind { case today, mushaf, house, sliders }
    let kind: Kind
    let filled: Bool

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 24
            let dx = (size.width - 24 * s) / 2, dy = (size.height - 24 * s) / 2
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * s, y: dy + y * s) }
            let stroke = StrokeStyle(lineWidth: 1.7 * s, lineCap: .round, lineJoin: .round)
            let ink = GraphicsContext.Shading.foreground
            let cream = GraphicsContext.Shading.color(Palette.raised)

            switch kind {
            case .today:
                // Sun rising over a Najdi wall with triangular vents.
                var sun = Path()
                let c = p(12, 14.5), r = 5.2 * s
                for i in 0...24 {
                    let a = Double.pi + Double.pi * Double(i) / 24
                    let pt = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
                    i == 0 ? sun.move(to: pt) : sun.addLine(to: pt)
                }
                sun.closeSubpath()
                if filled { ctx.fill(sun, with: .color(Palette.raised)) }
                ctx.stroke(sun, with: ink, style: stroke)
                var rays = Path()
                for deg in [-90.0, -135.0, -45.0] {
                    let a = deg * .pi / 180
                    rays.move(to: CGPoint(x: c.x + (r + 2.2 * s) * cos(a), y: c.y + (r + 2.2 * s) * sin(a)))
                    rays.addLine(to: CGPoint(x: c.x + (r + 4.2 * s) * cos(a), y: c.y + (r + 4.2 * s) * sin(a)))
                }
                ctx.stroke(rays, with: ink, style: stroke)
                var wall = Path()
                wall.move(to: p(2.5, 14.5)); wall.addLine(to: p(21.5, 14.5))
                wall.move(to: p(4, 21)); wall.addLine(to: p(20, 21))
                ctx.stroke(wall, with: ink, style: stroke)
                for x in [7.0, 12.0, 17.0] {
                    var v = Path()
                    v.move(to: p(x - 1.4, 19)); v.addLine(to: p(x, 16.9)); v.addLine(to: p(x + 1.4, 19)); v.closeSubpath()
                    ctx.fill(v, with: ink)
                }

            case .mushaf:
                // A closed mushaf: spine on the right (Arabic binding), a gold-style diamond on the cover.
                let cover = Path(roundedRect: CGRect(origin: p(5, 3), size: CGSize(width: 14 * s, height: 18 * s)),
                                 cornerRadius: 2.2 * s)
                if filled { ctx.fill(cover, with: cream) }
                ctx.stroke(cover, with: ink, style: stroke)
                var spine = Path()
                spine.move(to: p(16, 3.4)); spine.addLine(to: p(16, 20.6))
                ctx.stroke(spine, with: ink, style: stroke)
                var diamond = Path()
                diamond.move(to: p(10.5, 8.2)); diamond.addLine(to: p(13.6, 12))
                diamond.addLine(to: p(10.5, 15.8)); diamond.addLine(to: p(7.4, 12)); diamond.closeSubpath()
                ctx.fill(diamond, with: filled ? .color(Palette.red) : ink)

            case .house:
                // A Najdi house: crenellated parapet, a triangular vent and an arched door.
                var house = Path()
                house.move(to: p(4, 21)); house.addLine(to: p(4, 9.5))
                var x: CGFloat = 4
                while x < 20 {
                    house.addLine(to: p(x + 2, 6.5)); house.addLine(to: p(x + 4, 9.5))
                    x += 4
                }
                house.addLine(to: p(20, 21)); house.closeSubpath()
                if filled { ctx.fill(house, with: cream) }
                ctx.stroke(house, with: ink, style: stroke)
                var vent = Path()
                vent.move(to: p(10.6, 13.6)); vent.addLine(to: p(12, 11.6)); vent.addLine(to: p(13.4, 13.6)); vent.closeSubpath()
                ctx.fill(vent, with: ink)
                var door = Path()
                door.move(to: p(9.8, 21)); door.addLine(to: p(9.8, 17.6))
                door.addQuadCurve(to: p(14.2, 17.6), control: p(12, 14.6))
                door.addLine(to: p(14.2, 21))
                if filled { ctx.fill(door, with: .color(Palette.red)) }
                ctx.stroke(door, with: ink, style: stroke)

            case .sliders:
                // Three sliders, knobs punched out of the line.
                let rows: [(CGFloat, CGFloat)] = [(7, 15.5), (12, 8.5), (17, 13.5)]
                var lines = Path()
                for (y, _) in rows { lines.move(to: p(3.5, y)); lines.addLine(to: p(20.5, y)) }
                ctx.stroke(lines, with: ink, style: stroke)
                for (y, kx) in rows {
                    let knob = Path(ellipseIn: CGRect(x: dx + (kx - 2.4) * s, y: dy + (y - 2.4) * s, width: 4.8 * s, height: 4.8 * s))
                    ctx.fill(knob, with: filled ? cream : .color(Palette.card))
                    ctx.stroke(knob, with: ink, style: stroke)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Sheets

extension View {
    /// Sheets sit on matte paper (not the system's translucent glass) with the card corner radius.
    func paperSheet(_ color: Color = Palette.paper) -> some View {
        presentationBackground(color)
            .presentationCornerRadius(30)
    }
}
