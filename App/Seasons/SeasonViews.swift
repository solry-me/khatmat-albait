import SwiftUI
import WirdCore

/// Home's way into the last ten nights' page, at the top of the day card on each of the ten
/// nights. It opens a page, so it is a secondary action (PRESSABLE): flat, outlined, ending in ‹;
/// the saffron moon says the night is special.
struct LastTenButton: View {
    let text: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: "moon.stars.fill").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.saffron)
                Text(text).font(Typo.display(15)).padding(.top, 2)     // Baloo sits high in its line box
                Chevron()
            }
            .padding(.horizontal, 14)
        }
        .buttonStyle(SecondaryButtonStyle(height: 36, radius: 18, fullWidth: false))
        .fixedSize()
        .accessibilityHint(Copy.LastTen.title)
    }
}

/// The last ten nights page, always in the night theme: a trail. The painting is a night path
/// through the dunes to the Eid crescent; the ten nights stand on it, lit as their deeds are done,
/// tonight ringed, and the path itself glows between finished nights, so the walk so far reads as
/// one line (Hamza, 16 Dec 2026). Tonight's title sits in the sky under the sheet's handle. Then
/// tonight's deeds and the du'a.
struct LastTenView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let tonight: Int? = { if case let .ramadan(_, _, t?) = model.season { return t } else { return nil } }()
        ScrollView {
            VStack(spacing: 0) {
                trail(tonight: tonight)
                VStack(alignment: .leading, spacing: 0) {
                    deeds
                    dua.padding(.top, 28)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, -12)
                .padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The painting, square, melting into the page at its foot, with the nights on its path and
    /// tonight's title in its sky.
    private func trail(tonight: Int?) -> some View {
        GeometryReader { g in
            let side = g.size.width
            ZStack(alignment: .topLeading) {
                LastTenPainting()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                if let tonight {
                    let nights = Array(21...max(21, ramadanLength))
                    // The walked path: a warm line along the painted path from each finished night
                    // to the next finished one, or on to tonight. A missed night leaves the path
                    // dark there, without any mark against it.
                    ForEach(Array(nights.prefix(TrailStops.all.count).dropLast().enumerated()), id: \.offset) { i, n in
                        if isLit(n, tonight: tonight) && (n + 1 == tonight || isLit(n + 1, tonight: tonight)) {
                            let width = (TrailStops.all[i].width + TrailStops.all[i + 1].width) / 2 * side
                            let leg = TrailStops.leg(i, side: side)
                            leg.stroke(Color(hex: 0xFFC46E).opacity(0.75),
                                       style: StrokeStyle(lineWidth: max(4, width * 0.55), lineCap: .round, lineJoin: .round))
                                .blur(radius: 5)
                            leg.stroke(Color(hex: 0xFFF0D2),
                                       style: StrokeStyle(lineWidth: max(1.5, width * 0.16), lineCap: .round, lineJoin: .round))
                        }
                    }
                    ForEach(Array(nights.prefix(TrailStops.all.count).enumerated()), id: \.element) { i, n in
                        let stop = TrailStops.all[i]
                        NightMarker(number: n, state: n == tonight ? .tonight : (isLit(n, tonight: tonight) ? .lit : .ahead),
                                    size: n == tonight ? 38 : max(26, min(30, stop.width * side * 0.8)))
                            .position(x: stop.x * side, y: stop.y * side)
                        if n == tonight {
                            // Say which one is tonight, beside it on the path's open side.
                            Text(Copy.LastTen.tonight)
                                .font(Typo.ui(12, .bold)).foregroundStyle(Color(hex: 0xF3EADB))
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(Color(hex: 0x141A22).opacity(0.72), in: Capsule())
                                .fixedSize()
                                .position(x: stop.x * side - 54, y: stop.y * side)
                        }
                    }
                }
                ScreenHeader(title: tonight.map(Copy.Season.night) ?? Copy.LastTen.title,
                             subtitle: model.season.isOddLastTenNight ? Copy.LastTen.oddNight : nil)
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 24)      // clear of the sheet's handle
                    .frame(width: side, alignment: .top)
                    .environment(\.layoutDirection, .rightToLeft)   // the header reads right to left
            }
            .environment(\.layoutDirection, .leftToRight)      // positions are the painting's own
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var ramadanLength: Int {
        if case let .ramadan(_, length, _) = model.season { return length }
        return 30
    }

    /// A night is lit when one of its deeds was done. Deeds are kept on the day whose evening the
    /// night falls in, which is as far from today as the night is from tonight.
    private func isLit(_ night: Int, tonight: Int) -> Bool {
        if night > tonight { return false }
        return model.state.days[model.nightDay.adding(days: night - tonight)]?.night.isEmpty == false
    }

    /// Tonight's four deeds, the same tile Home gives each prayer with the deed's icon on it: the
    /// tile, the deed's name under it, and the palm tick once done. No count: the ticks are the count.
    private var deeds: some View {
        let done = model.state.days[model.nightDay]?.night ?? []
        return VStack(alignment: .leading, spacing: 12) {
            Text(Copy.LastTen.deedsTitle).font(Typo.display(19)).foregroundStyle(Palette.ink)
            HStack(alignment: .top, spacing: 0) {
                ForEach(NightDeed.allCases, id: \.self) { deed in
                    DeedTile(deed: deed, done: done.contains(deed)) {
                        withAnimation(.spring(response: 0.35)) { model.toggleNightDeed(deed) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            // Room for the ticks, which sit on the tiles' corners, to stay well inside the card.
            .padding(.top, 20).padding(.bottom, 14).padding(.horizontal, 10)
            .panel(padding: 0)
        }
        .sensoryFeedback(.selection, trigger: model.state.days[model.nightDay]?.night ?? [])
    }

    /// The du'a: one display panel.
    private var dua: some View {
        VStack(spacing: 8) {
            Text(Copy.LastTen.dua)
                .font(Typo.naskh(26))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
                .lineSpacing(6)
            Text(Copy.LastTen.duaSource).font(Typo.small).foregroundStyle(Palette.ink3)
        }
        .frame(maxWidth: .infinity)
        .panel(padding: 18)
    }
}

/// One of tonight's deeds: its icon (a prayer rug, the mushaf, raised palms, a hand giving coins)
/// on a raised tile with its tick box in the corner (empty, then the palm tick), and its name under
/// it. Home's prayer tile (PrayerStep) with the deed's icon; the whole tile and its name are one
/// button. Icons, not paintings: the paintings stood apart from every other screen (Hamza).
struct DeedTile: View {
    let deed: NightDeed
    let done: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                // The app's one icon style (SF Symbols weight), ink; palm once the deed is done.
                let symbol = Art.deedIcon(deed)
                Group {
                    if symbol.hasPrefix("glyph-") {
                        Image(symbol).renderingMode(.template).resizable().scaledToFit()
                            .frame(width: 34, height: 34)
                    } else {
                        Image(systemName: symbol).font(.system(size: 28, weight: .semibold))
                    }
                }
                .foregroundStyle(done ? Palette.palm : Palette.ink)
                .frame(width: 70, height: 70)
                .frosted(radius: 18)
                    .overlay(alignment: .topLeading) {
                        CheckDot(kind: .done, on: done, size: 22).padding(5)
                    }
                Text(Copy.LastTen.deedLong(deed))
                    .font(Typo.ui(13, .bold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.LastTen.deedLong(deed))
        .accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { action() }
    }
}

/// Where the ten nights stand on the trail painting, in its own 0–1 coordinates (traced from the
/// path's centre line, spaced closer as the path recedes). `width` is the path's width there.
enum TrailStops {
    struct Stop { let x: CGFloat; let y: CGFloat; let width: CGFloat }
    static let all: [Stop] = [
        Stop(x: 0.4917, y: 0.9287, width: 0.0921),
        Stop(x: 0.4321, y: 0.8232, width: 0.0777),
        Stop(x: 0.4619, y: 0.7178, width: 0.0633),
        Stop(x: 0.5586, y: 0.6709, width: 0.0569),
        Stop(x: 0.6040, y: 0.6006, width: 0.0474),
        Stop(x: 0.5034, y: 0.5537, width: 0.0410),
        // 27 and 28 slid apart along the path (a quarter back towards 26, an eighth on towards 29):
        // where the path bends they stood 24 pt apart, closer than their discs are wide.
        Stop(x: 0.4394, y: 0.5362, width: 0.0378),
        Stop(x: 0.4450, y: 0.4670, width: 0.0298),
        Stop(x: 0.5361, y: 0.4365, width: 0.0250),
        Stop(x: 0.4927, y: 0.3896, width: 0.0200),
    ]

    /// Points on the painted path's centre line where it bends further than a smooth curve through
    /// the stops would go, keyed by the stop they follow (after the seventh it swings out left).
    static let bends: [Int: [CGPoint]] = [6: [CGPoint(x: 0.392, y: 0.503)]]

    /// The centre line through every stop and bend, and where each stop is in it.
    private static let line: (points: [CGPoint], stops: [Int]) = {
        var points: [CGPoint] = [], stops: [Int] = []
        for (i, s) in all.enumerated() {
            stops.append(points.count)
            points.append(CGPoint(x: s.x, y: s.y))
            points += bends[i] ?? []
        }
        return (points, stops)
    }()

    /// The path from stop `i` to stop `i + 1`, smooth (Catmull-Rom through the centre line, as
    /// Béziers), in a square of `side` points.
    static func leg(_ i: Int, side: CGFloat) -> Path {
        let (points, stops) = line
        func at(_ k: Int) -> CGPoint {
            let p = points[min(max(k, 0), points.count - 1)]
            return CGPoint(x: p.x * side, y: p.y * side)
        }
        var path = Path()
        path.move(to: at(stops[i]))
        for k in stops[i]..<stops[i + 1] {
            let p0 = at(k - 1), p1 = at(k), p2 = at(k + 1), p3 = at(k + 2)
            path.addCurve(to: p2,
                          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        return path
    }
}

/// One night on the trail: lit (its deeds done, a warm glow), tonight (ringed in saffron), or
/// still ahead (quiet). Always numbered.
struct NightMarker: View {
    enum Mark { case lit, tonight, ahead }
    let number: Int
    let state: Mark
    let size: CGFloat

    var body: some View {
        let cream = Color(hex: 0xF3EADB)
        Text(number.ar)
            .font(Typo.display(state == .tonight ? 16 : 13))
            .padding(.top, 2)
            .foregroundStyle(state == .lit ? Palette.onAccent : (state == .tonight ? cream : Color(hex: 0xC4BCB0)))
            .frame(width: size, height: size)
            .background {
                switch state {
                case .lit: Circle().fill(Color(hex: 0xF2D9A2)).shadow(color: Color(hex: 0xF2C878).opacity(0.6), radius: 9)
                case .tonight: Circle().fill(Color(hex: 0x141A22))
                    .overlay(Circle().strokeBorder(Palette.saffron, lineWidth: 3))
                    .background(Circle().fill(Palette.saffron.opacity(0.25)).padding(-5))
                case .ahead: Circle().fill(Color(hex: 0x141A22).opacity(0.78))
                    .overlay(Circle().strokeBorder(Color(hex: 0x8693A0), lineWidth: 1.5))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Copy.Season.night(number))
            .accessibilityValue(state == .lit ? Copy.Common.done : "")
    }
}

/// The painting at the top of the Last Ten page: the trail, square, the same everywhere.
struct LastTenPainting: View {
    var body: some View {
        GeometryReader { g in
            Image(Art.lastTen).resizable().scaledToFill()
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// After Ramadan: six fasts of Shawwal and a lighter wird so the habit continues.
struct ShawwalCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let year = model.hijriToday.year
        let done = model.state.shawwalFasts[year] ?? []
        VStack(alignment: .leading, spacing: 14) {
            Text(Copy.Shawwal.sixTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { i in
                    let on = done.contains(i)
                    Button { model.toggleShawwalFast(i) } label: {
                        DayTile(number: i + 1, mark: on ? .done : .open, stretch: true, size: 44)
                    }
                    .buttonStyle(FlatPressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            if model.state.goal.isKhatmah {
                Text(Copy.Shawwal.continueTitle).font(Typo.display(16)).foregroundStyle(Palette.ink).padding(.top, 4)
                Text(Copy.Shawwal.continueBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                Button(Copy.Shawwal.continueButton) { model.setGoal(.daily(pages: 5)) }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
        .sticker(padding: 16)
    }
}
