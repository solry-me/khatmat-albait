import SwiftUI
import WirdCore

/// Home card during the last ten nights: a row that opens the page (so it ends with ‹), with
/// tonight's deeds as a count.
struct LastTenCard: View {
    @Environment(AppModel.self) private var model
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                IconTile(symbol: "moon.stars.fill")
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.LastTen.title).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    Text(Copy.LastTen.dua).font(Typo.naskh(15)).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                let done = model.state.days[model.nightDay]?.night.count ?? 0
                Badge(text: Copy.Home.progress(done, NightDeed.allCases.count), tone: done == NightDeed.allCases.count ? .done : .going)
                Chevron()
            }
            .sticker(padding: 12, fill: Palette.card)
        }
        .buttonStyle(.plain)
    }
}

/// The last ten nights page, always in the night theme: a trail. The painting is a night path
/// through the dunes to the Eid crescent; the ten nights stand on it, lit as their deeds are done,
/// tonight ringed. Tonight's title sits in the sky beside the sheet's ✕. Then tonight's deeds (a
/// plain list) and the du'a.
struct LastTenView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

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
                             subtitle: model.season.isOddLastTenNight ? Copy.LastTen.oddNight : nil,
                             tile: .close({ dismiss() }))
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 12)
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

    /// Tonight's four deeds as small paintings, the same tile Home gives each prayer: the picture,
    /// the deed's name under it, and the palm tick once done. No count: the ticks are the count.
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
            .padding(.top, 16).padding(.bottom, 12)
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

/// One of tonight's deeds: its painting (a prayer rug, a mushaf on its stand, hands raised in du'a,
/// a hand giving coins) as a raised tile with its tick box in the corner (empty, then the palm
/// tick), and its name under it. Home's prayer tile (PrayerStep) with a deed's picture; the whole
/// tile and its name are one button.
struct DeedTile: View {
    let deed: NightDeed
    let done: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                let tile = RoundedRectangle(cornerRadius: 18, style: .continuous)
                Image(Art.deed(deed)).resizable().scaledToFill()
                    .frame(width: 74, height: 74)
                    .clipShape(tile)
                    .overlay(tile.strokeBorder(Palette.edge, lineWidth: 2))
                    .background(tile.fill(Palette.lift).offset(y: 3))
                    .overlay(alignment: .topLeading) {
                        CheckDot(kind: .done, on: done, size: 22).offset(x: -6, y: -6)
                    }
                    .padding(.bottom, 3)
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
        Stop(x: 0.4180, y: 0.5303, width: 0.0378),
        Stop(x: 0.4307, y: 0.4717, width: 0.0298),
        Stop(x: 0.5361, y: 0.4365, width: 0.0250),
        Stop(x: 0.4927, y: 0.3896, width: 0.0200),
    ]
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
