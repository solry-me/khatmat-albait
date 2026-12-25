import SwiftUI
import WirdCore

/// Home's way into the last ten nights' page, at the top of the day card on each of the ten
/// nights. It opens a page, so it is a secondary action, a glass pill ending in ‹; the saffron moon says
/// the night is special.
struct LastTenButton: View {
    let text: String
    var action: () -> Void

    var body: some View {
        SeasonLineButton(text: text, symbol: "moon.stars.fill", hint: Copy.LastTen.title, action: action)
    }
}

/// A season line that opens something (the day card's top): a small glass pill ending in the
/// standard chevron. The Last Ten's way in, and Ramadan's leftover at Eid and in Shawwal.
struct SeasonLineButton: View {
    let text: String
    var symbol: String? = nil
    let hint: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.saffron)
                        .accessibilityHidden(true)
                }
                Text(text).font(Typo.display(15)).padding(.top, 2)     // Baloo sits high in its line box
                    .multilineTextAlignment(.leading)
                Chevron()
            }
            .padding(.horizontal, 14)
        }
        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHint(hint)
    }
}

/// A time of day in the selected prayer city. The picker uses a fixed date and zone so
/// today's DST transitions on the device cannot change the selected hour or minute.
struct NightReminderControl: View {
    @Environment(AppModel.self) private var model
    private let zone = TimeZone(secondsFromGMT: 0)!

    private var selection: Binding<Date> {
        Binding(get: {
            Date(timeIntervalSinceReferenceDate: TimeInterval(model.settings.nightReminderMinute * 60))
        }, set: { value in
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            let time = calendar.dateComponents([.hour, .minute], from: value)
            if let hour = time.hour, let minute = time.minute {
                model.settings.nightReminderMinute = hour * 60 + minute
            }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ListRow(symbol: "moon.stars.fill", title: Copy.LastTen.reminder, subtitle: Copy.LastTen.reminderHint,
                    controlSpeaks: true) {
                Toggle(Copy.LastTen.reminder, isOn: model.reminderBinding(\.nightEnabled)).labelsHidden()
            }
            if model.remindersAllowed && model.settings.nightEnabled {
                DatePicker(Copy.LastTen.reminderTime, selection: selection, displayedComponents: .hourAndMinute)
                    .environment(\.timeZone, zone)
            }
        }
    }
}

/// The last ten nights page, always in the night theme: a trail. The painting is a night path
/// through the dunes to the Eid crescent; the ten nights stand on it, lit as their deeds are done,
/// tonight ringed. The painted path itself lights up, warm, as far as the nights are kept, and
/// fades out towards the night still to do (owner, 17 Dec 2026: the path lit, not a line drawn
/// over it). Tonight's title sits in the sky under the sheet's handle. Then tonight's deeds and
/// the du'a, on the dunes' colour carried down the page.
struct LastTenView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let tonight: Int? = { if case let .ramadan(_, _, t?) = model.season { return t } else { return nil } }()
        GeometryReader { outer in
            ScrollView {
                VStack(spacing: 0) {
                    trail(tonight: tonight)
                    VStack(alignment: .leading, spacing: 0) {
                        deeds
                        dua.padding(.top, 28)
                        // In a card like every other list row (it lay bare on the dunes; r41 #10).
                        GroupCard { NightReminderControl() }.padding(.top, 20)
                        if model.remindersDenied, let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            Link(destination: url) {
                                Text(Copy.Settings.notificationSettings).font(Typo.caption)
                                    // 44 pt to press in the room of its one line.
                                    .contentShape(Rectangle().inset(by: -13))
                            }
                        }
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, -12)
                    .padding(.bottom, 40)
                }
                .frame(minHeight: outer.size.height, alignment: .top)
                .background(alignment: .top) { DuneWash(side: outer.size.width) }
            }
            .scrollIndicators(.hidden)
        }
        .background(LinearGradient(colors: [Color(hex: 0x1C1118), DuneWash.foot], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea())
        // The nights' painting above: its deeds are frosted glass, like Home's cards over its sky.
        .environment(\.skySurface, true)
        .environment(\.colorScheme, .dark)
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The painting, square, melting into the page at its foot, with the nights on its path and
    /// tonight's title in its sky.
    private func trail(tonight: Int?) -> some View {
        GeometryReader { g in
            let side = g.size.width
            ZStack(alignment: .topLeading) {
                ZStack {
                    LastTenPainting()
                    if let tonight {
                        let light = walk(tonight: tonight)
                        LastTenPainting(lit: true)
                            .mask(TrailLight(full: light.full, end: light.end))
                            .animation(.easeInOut(duration: 0.9), value: light.end)
                    }
                }
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                if let tonight {
                    let nights = Array(21...max(21, ramadanLength))
                    ForEach(Array(nights.prefix(TrailStops.all.count).enumerated()), id: \.element) { i, n in
                        let stop = TrailStops.all[i]
                        let size = NightMarker.size(at: stop, tonight: n == tonight)
                        NightMarker(number: n, state: n == tonight ? .tonight : (isLit(n, tonight: tonight) ? .lit : .ahead),
                                    size: size)
                            .position(x: stop.x * side, y: stop.y * side)
                        // Say which one is tonight, beside it on the side its neighbours leave
                        // open: on later nights the next marker sat inside a label always on the
                        // left (r32). At accessibility sizes the label is too big for the path; the
                        // cream ring and the title already say tonight.
                        if n == tonight && !typeSize.isAccessibilitySize {
                            let near = [i - 1, i + 1].filter { TrailStops.all.indices.contains($0) }.map { TrailStops.all[$0].x }
                            let leftTaken = near.contains { $0 < stop.x - 0.02 }
                            let rightTaken = near.contains { $0 > stop.x + 0.02 }
                            let toRight = leftTaken && !rightTaken
                            Text(Copy.LastTen.tonight)
                                .font(Typo.ui(12, .bold)).foregroundStyle(Color(hex: 0xF3EADB))
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(Palette.night.opacity(0.72), in: Capsule())
                                .fixedSize()
                                .accessibilityHidden(true)      // the night itself says it
                                .position(x: stop.x * side + (toRight ? 1 : -1) * (size / 2 + 35), y: stop.y * side)
                        }
                    }
                }
                ScreenHeader(title: tonight.map(Copy.Season.night) ?? Copy.LastTen.title,
                             subtitle: model.season.isOddLastTenNight ? Copy.LastTen.oddNight : nil)
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 24)      // clear of the sheet's handle
                    .frame(width: side, alignment: .top)
                    .environment(\.layoutDirection, .rightToLeft)   // the header reads right to left
                    // Drawn over the nights, but read before them.
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(1)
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

    /// How far the light has walked along the path: full as far as the last night kept before the
    /// night still to do, then fading out at that night. The night still to do is tonight, or
    /// tomorrow night once all of tonight's deeds are done; after the last night, the light runs on
    /// to the crescent. A missed night on the way stays dark on a lit path, with no mark against it.
    private func walk(tonight: Int) -> (full: CGFloat, end: CGFloat) {
        let count = min(ramadanLength - 20, TrailStops.all.count)
        let tonightDone = (model.state.days[model.nightDay]?.night.count ?? 0) >= NightDeed.allCases.count
        let next = tonight - 21 + (tonightDone ? 1 : 0)
        guard next < count else { return (TrailStops.length, TrailStops.length) }
        let kept = (0..<max(0, next)).last(where: { isLit(21 + $0, tonight: tonight) })
        return (kept.map(TrailStops.along) ?? 0, TrailStops.along(max(0, next)))
    }

    /// A night is lit when one of its deeds was done. Deeds are kept on the day whose evening the
    /// night falls in, which is as far from today as the night is from tonight.
    private func isLit(_ night: Int, tonight: Int) -> Bool {
        if night > tonight { return false }
        return model.state.days[model.nightDay.adding(days: night - tonight)]?.night.isEmpty == false
    }

    /// Tonight's four deeds, each a frosted tile with the deed's icon and its name under it, filling
    /// palm once done. No count: the filled tiles are the count.
    private var deeds: some View {
        let done = model.state.days[model.nightDay]?.night ?? []
        // By day the night hasn't begun: the tiles wait for Maghrib, said in one plain line (r36).
        let open = model.isNightNow
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.LastTen.deedsTitle).font(Typo.display(19)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if !open { Text(Copy.LastTen.deedsAfterMaghrib).font(Typo.small).foregroundStyle(Palette.inkSoft) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top),
                                     count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 16) {
                ForEach(NightDeed.allCases, id: \.self) { deed in
                    DeedTile(deed: deed, done: done.contains(deed)) {
                        withAnimation(.spring(response: 0.35)) { model.toggleNightDeed(deed) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .disabled(!open)
            .opacity(open ? 1 : 0.5)
            .padding(.top, 16).padding(.bottom, 14).padding(.horizontal, 10)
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
/// on a frosted tile, its name under it; the whole tile and its name are one button. Done, the tile
/// fills palm like a Control Centre toggle, no tick (owner, 17 Dec 2026: the corner tick looked bad).
struct DeedTile: View {
    let deed: NightDeed
    let done: Bool
    let action: () -> Void
    /// iOS's Differentiate Without Colour: a bare check by the name as well, as on Home's prayers.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                // The app's one icon style (SF Symbols weight), ink; dark on the palm tile once done.
                let symbol = Art.deedIcon(deed)
                Group {
                    if symbol.hasPrefix("glyph-") {
                        Image(symbol).renderingMode(.template).resizable().scaledToFit()
                            .frame(width: 34, height: 34)
                    } else {
                        Image(systemName: symbol).font(.system(size: 28, weight: .semibold))
                    }
                }
                .foregroundStyle(done ? Palette.onAccent : Palette.ink)
                .frame(width: 70, height: 70)
                .frosted(radius: 18, tint: done ? Palette.palm : nil)
                .animation(.spring(duration: 0.3), value: done)
                HStack(spacing: 4) {
                    if done && withoutColour { ListCheck(kind: .done, size: 12) }
                    // Let the full name set the row height.
                    Text(Copy.LastTen.deedLong(deed))
                        .font(Typo.ui(13, .bold)).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        // The button itself, not an element standing for it: by day, while the tiles wait for Maghrib, VoiceOver says
        // they are dimmed.
        .accessibilityLabel(Copy.LastTen.deedLong(deed))
        .accessibilityValue(done ? Copy.Common.done : "")
        .accessibilityAddTraits(done ? .isSelected : [])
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
        // 26 eased a tenth of the way back towards 25, clear of tonight's disc when tonight is 27.
        Stop(x: 0.5135, y: 0.5584, width: 0.0416),
        // 27 and 28 slid apart along the path (a quarter back towards 26, an eighth on towards 29):
        // where the path bends they stood 24 pt apart, closer than their discs are wide.
        Stop(x: 0.4394, y: 0.5362, width: 0.0378),
        Stop(x: 0.4450, y: 0.4670, width: 0.0298),
        Stop(x: 0.5361, y: 0.4365, width: 0.0250),
        Stop(x: 0.4927, y: 0.3896, width: 0.0200),
    ]

    /// Points on the painted path's centre line where it bends further than a smooth curve through
    /// the stops would go, keyed by the stop they follow (after the seventh it swings out left).
    static let bends: [Int: [Stop]] = [6: [Stop(x: 0.392, y: 0.503, width: 0.034)]]
    /// Where the path comes in below the painting's foot, and where it meets the horizon under the
    /// crescent.
    static let entry = Stop(x: 0.494, y: 1.03, width: 0.10)
    static let horizon = Stop(x: 0.4995, y: 0.372, width: 0.006)

    /// The centre line from the foot through every night and bend to the horizon, smooth
    /// (Catmull-Rom), as short straight pieces: each point, the path's width there, how far along
    /// the path it is, and which point each night stands on.
    struct Walk { var points: [Stop] = []; var along: [CGFloat] = []; var stopAt: [Int] = [] }
    static let walk: Walk = {
        var keys: [Stop] = [entry], stopKey: [Int] = []
        for (i, s) in all.enumerated() {
            stopKey.append(keys.count)
            keys.append(s)
            keys += bends[i] ?? []
        }
        keys.append(horizon)
        var w = Walk()
        let steps = 24
        for k in 0..<(keys.count - 1) {
            if stopKey.contains(k) { w.stopAt.append(w.points.count) }
            let p0 = keys[max(k - 1, 0)], p1 = keys[k], p2 = keys[k + 1], p3 = keys[min(k + 2, keys.count - 1)]
            for j in 0..<steps {
                let t = CGFloat(j) / CGFloat(steps), u = 1 - t
                func bez(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                    let c1 = b + (c - a) / 6, c2 = c - (d - b) / 6
                    return u * u * u * b + 3 * u * u * t * c1 + 3 * u * t * t * c2 + t * t * t * c
                }
                w.points.append(Stop(x: bez(p0.x, p1.x, p2.x, p3.x), y: bez(p0.y, p1.y, p2.y, p3.y),
                                     width: p1.width + (p2.width - p1.width) * t))
            }
        }
        w.points.append(keys[keys.count - 1])
        var run: CGFloat = 0
        for (k, p) in w.points.enumerated() {
            if k > 0 { run += hypot(p.x - w.points[k - 1].x, p.y - w.points[k - 1].y) }
            w.along.append(run)
        }
        return w
    }()

    /// How far along the path night `i` (0 = the 21st) stands, and the whole path's length.
    static func along(_ i: Int) -> CGFloat { walk.along[walk.stopAt[i]] }
    static var length: CGFloat { walk.along[walk.along.count - 1] }
}

/// Lamplight on the painted path, as a mask for the lit painting: full as far as `full` along the
/// path, fading out by `end`, never past it, so the light reaches towards the night still to do.
/// Drawn along the centre line, wide enough for the path and its glow (grey strokes, near over
/// far, so pieces never add up), then read as alpha. It animates, so the light walks on.
struct TrailLight: View, Animatable {
    var full: CGFloat
    var end: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(full, end) }
        set { full = newValue.first; end = newValue.second }
    }

    var body: some View {
        Canvas { ctx, size in
            let side = size.width
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            let w = TrailStops.walk
            for k in stride(from: w.points.count - 1, through: 1, by: -1) {
                let s = w.along[k]
                let v: CGFloat = s <= full ? 1 : (end > full ? pow(max(0, 1 - (s - full) / (end - full)), 1.2) : 0)
                guard v > 0.004 else { continue }
                let a = w.points[k - 1], b = w.points[k]
                var piece = Path()
                piece.move(to: CGPoint(x: a.x * side, y: a.y * side))
                piece.addLine(to: CGPoint(x: b.x * side, y: b.y * side))
                ctx.stroke(piece, with: .color(Color(white: v)),
                           style: StrokeStyle(lineWidth: max(6, a.width * 2.6 * side), lineCap: .round))
            }
        }
        .luminanceToAlpha()
        .blur(radius: 4)
        .allowsHitTesting(false)
    }
}

/// The page under the trail painting: the dunes' own umber carried down the page, deepening to
/// the night, so the sheet is one scene from the sky to its foot as the other screens are over
/// their sky (owner, 17 Dec 2026: "make this screen have a gradient downwards like the others").
struct DuneWash: View {
    let side: CGFloat
    static let duneTone = Tone(hex: 0x42282A)
    static let dune = Color(duneTone)
    static let foot = Palette.night

    var body: some View {
        VStack(spacing: 0) {
            Self.dune.frame(height: side * 0.88)
LinearGradient(from: Self.duneTone, dark: true)
        }
        .accessibilityHidden(true)
    }
}

/// One night on the trail: lit (its deeds done, a warm glow), tonight (ringed in cream), or
/// still ahead (quiet). Always numbered.
struct NightMarker: View {
    enum Mark { case lit, tonight, ahead }
    let number: Int
    let state: Mark
    let size: CGFloat

    /// Smaller as the path recedes, like the path itself: 30 pt at the foot to 20 at the horizon,
    /// tonight a quarter larger. A fixed 38 pt for tonight overlapped its neighbours up the path,
    /// where the nights stand under 30 pt apart (r44: 27 covered 26 and touched 28).
    static func size(at stop: TrailStops.Stop, tonight: Bool) -> CGFloat {
        let near = min(1, max(0, (stop.width - 0.02) / 0.072))
        let base = 20 + near * 10
        return tonight ? max(28, base * 1.25) : base
    }

    var body: some View {
        let cream = Color(hex: 0xF3EADB)
        Text(number.ar)
            .font(Typo.display(state == .tonight ? max(13, size * 0.43) : max(10.5, size * 0.44)))
            .lineLimit(1).minimumScaleFactor(0.5)      // fixed discs on the painting
            .padding(.top, 2)
            .foregroundStyle(state == .lit ? Palette.onAccent : (state == .tonight ? cream : Color(hex: 0xC6C3BD)))
            .frame(width: size, height: size)
            .background {
                switch state {
                case .lit: Circle().fill(Color(hex: 0xF2D9A2)).shadow(color: Color(hex: 0xF2C878).opacity(0.6), radius: 9)
                // Tonight: a cream ring and a soft moonlit halo, not a yellow ring (18 Dec 2026).
                case .tonight: Circle().fill(Palette.night)
                    .overlay(Circle().strokeBorder(cream, lineWidth: 2.5))
                    .background(Circle().fill(cream.opacity(0.18)).padding(-size * 0.11))
                case .ahead: Circle().fill(Palette.night.opacity(0.78))
                    .overlay(Circle().strokeBorder(Color(hex: 0x8798B0), lineWidth: 1.5))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Copy.Season.night(number))
            .accessibilityValue(state == .lit ? Copy.Common.done : (state == .tonight ? Copy.LastTen.tonight : ""))
    }
}

/// The painting at the top of the Last Ten page: the trail, square, the same everywhere; `lit`, the
/// same painting with its path in lamplight.
struct LastTenPainting: View {
    var lit = false

    var body: some View {
        GeometryReader { g in
            Image(lit ? Art.lastTenLit : Art.lastTen).resizable().scaledToFill()
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// After Ramadan: the six fasts of Shawwal, and nothing else (the leftover of Ramadan's khatmah
/// has its own row on the day card, r36 #7). A plain count, «يومان من ٦», with one way to log a
/// fast and a quiet undo for the last one: six numbered boxes read as six dates, and tapping the
/// sixth lit the first (r36).
struct ShawwalCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let done = model.state.shawwalFasts[model.hijriToday.year] ?? []
        let kept = min(6, done.count)
        // No fasting on Eid day: the button waits, faded as anything that can't be pressed yet.
        let eidDay = model.season == .eid(day: 1)
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.Shawwal.sixTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if eidDay {
                    NoteLine(text: Copy.Shawwal.fromSecond, size: 13, align: .leading)
                } else if kept > 0 {
                    Text(Copy.Shawwal.kept(kept)).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                        .transition(.inTurn)
                }
            }
            let side = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                    : AnyLayout(HStackLayout(spacing: 12))
            side {
                if kept < 6 {
                    Button(Copy.Shawwal.logFast) { log(done) }
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                        // With the sixth taken back, once «تراجُع» has slid out of its place.
                        .transition(.inTurn(after: 0.25))
                }
                if kept > 0 {
                    Button(Copy.Circle.undo) { undo(done) }
                        .buttonStyle(QuietButtonStyle())
                        .accessibilityLabel(Copy.Shawwal.undoFast)
                        .transition(.inTurn)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .disabled(eidDay)
            .opacity(eidDay ? 0.45 : 1)
            .settlesFirst(kept == 6)        // with the sixth, «تراجُع» takes the place of the button just pressed
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .frosted()
        .sensoryFeedback(.selection, trigger: kept)
        .speaks(kept > 0 ? Copy.Shawwal.kept(kept) : nil)
    }

    /// Marks the lowest fast not yet kept (older saves may hold any of the six indices).
    private func log(_ done: Set<Int>) {
        guard let next = (0..<6).first(where: { !done.contains($0) }) else { return }
        // The sixth takes the button away, and «تراجُع» comes into its place.
        withAnimation(done.count < 5 ? Self.moves : Self.moves.onceGone) { model.toggleShawwalFast(next) }
    }

    /// Gives back the last fast kept.
    private func undo(_ done: Set<Int>) {
        guard let last = done.max() else { return }
        // The last of them takes the count away.
        withAnimation(done.count > 1 ? Self.moves : Self.moves.onceGone) { model.toggleShawwalFast(last) }
    }

    private static let moves = Animation.easeInOut(duration: 0.25)
}

/// «إكمال ختمة رمضان»: a short sheet from the leftover row on Eid and Shawwal days. Two ways to
/// finish the same plan; both keep every round left, only the pace and the finish day change
/// (r36 #3). The lighter way is left out when it would ask as much.
struct FinishRamadanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Done once the sheet is out of the way: a finish chosen takes both ways off it, and it emptied on its way down.
    let choose: (@escaping () -> Void) -> Void

    var body: some View {
        // Scrolls, so large text grows the buttons onto two lines instead of ending them in «…»
        // inside the half-height sheet (r37 AX check).
        ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            ScreenHeader(title: Copy.Shawwal.finishRamadanTitle,
                         subtitle: model.ramadanLeftover.map { Copy.Home.ramadanLeftover($0, rounds: model.khatmahRounds) })
            if let keep = model.keepPaceFinish {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Copy.Shawwal.keepPacePerDay(keep.perDay))
                        .font(Typo.ui(14, .medium)).foregroundStyle(Palette.inkSoft)
                    Button { choose { model.finishAtSamePace() }; dismiss() } label: {
                        Text(Copy.Shawwal.keepPace(until: model.hijriDayMonth(keep.end)))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                // The same shape as keeping pace: its pages over a real glass button. As quiet text
                // under the saffron one it read as a caption, not a choice (r36 check).
                if let light = model.lighterFinish {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.Shawwal.keepPacePerDay(light.perDay))
                            .font(Typo.ui(14, .medium)).foregroundStyle(Palette.inkSoft)
                        Button { choose { model.finishLighter() }; dismiss() } label: {
                            Text(Copy.Shawwal.lighter(until: model.hijriDayMonth(light.end)))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 28)
        .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
