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
                // Room for the lantern that hangs into the card from above.
                Color.clear.frame(width: 50, height: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.LastTen.title).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    Text(Copy.LastTen.dua).font(Typo.naskh(15)).foregroundStyle(Palette.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                let done = model.todayRecord.night.count
                CountPill(text: Copy.Home.progress(done, NightDeed.allCases.count), done: done == NightDeed.allCases.count)
                Chevron()
            }
            .sticker(padding: 12, fill: Palette.card)
            .overlay(alignment: .topLeading) {
                Image(Art.cutLantern).resizable().scaledToFit()
                    .frame(width: 64)
                    .padding(.leading, 10)
                    .offset(y: -30)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
    }
}

/// The last ten nights page, always in the night theme. At the top, the roof of Home's house with
/// four lanterns, one for each deed of the night, lit as the deeds are done; tonight's number over
/// its empty floor. Then the ten nights (a night lights when one of its deeds was done), tonight's
/// deeds, and the du'a.
struct LastTenView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let tonight: Int? = { if case let .ramadan(_, _, t?) = model.season { return t } else { return nil } }()
        ScrollView {
            VStack(spacing: 0) {
                hero(tonight: tonight)
                VStack(alignment: .leading, spacing: 0) {
                    if let tonight {
                        NightBeads(nights: 21...max(21, ramadanLength), tonight: tonight, lit: { isLit($0, tonight: tonight) })
                            .frame(maxWidth: .infinity)
                    }
                    deeds.padding(.top, 28)
                    dua.padding(.top, 34)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The painting, square, its floor melting into the page; tonight's number and, on odd nights,
    /// the Laylat al-Qadr badge stand on the empty floor. The sheet's close tile sits in the sky.
    private func hero(tonight: Int?) -> some View {
        ZStack(alignment: .bottom) {
            LastTenPainting(lit: model.todayRecord.night)
            LinearGradient(stops: [.init(color: Palette.paper.opacity(0), location: 0.62), .init(color: Palette.paper, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(spacing: 6) {
                Text(tonight.map(Copy.Season.night) ?? Copy.LastTen.title)
                    .font(Typo.display(42)).foregroundStyle(Palette.ink)
                    .padding(.bottom, -12)      // Baloo leaves a tall gap under its line
                if model.season.isOddLastTenNight {
                    Badge(text: Copy.Season.maybeQadr, icon: "sparkles")
                }
            }
            .padding(.bottom, 6)
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay(alignment: .topLeading) {
            BackTile(symbol: "xmark", color: Palette.sky, label: Copy.Common.close) { dismiss() }
                .padding(.top, 12)
                .padding(.leading, Metrics.gutter)
        }
    }

    private var ramadanLength: Int {
        if case let .ramadan(_, length, _) = model.season { return length }
        return 30
    }

    /// A night is lit when one of its deeds was done. Deeds are kept on the day whose evening the
    /// night falls in, which is as far from today as the night is from tonight.
    private func isLit(_ night: Int, tonight: Int) -> Bool {
        if night > tonight { return false }
        if night == tonight { return !model.todayRecord.night.isEmpty }
        return model.state.days[model.today.adding(days: night - tonight)]?.night.isEmpty == false
    }

    /// Tonight's four deeds: flat toggles. Done, a deed gets the palm tick (as a prayed prayer does
    /// on Home) and its lantern lights in the painting.
    private var deeds: some View {
        let done = model.todayRecord.night
        let all = NightDeed.allCases.count
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.LastTen.deedsTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    Text(Copy.LastTen.lanternsNote).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 0)
                CountPill(text: Copy.Home.progress(done.count, all), done: done.count == all)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(NightDeed.allCases, id: \.self) { deed in
                    let on = done.contains(deed)
                    let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                    Button { withAnimation(.spring(response: 0.35)) { model.toggleNightDeed(deed) } } label: {
                        HStack(spacing: 10) {
                            IconTile(symbol: deed.symbol, color: deed.color, size: 34)
                            Text(Copy.LastTen.deed(deed)).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                            Spacer(minLength: 0)
                            CheckDot(kind: .done, on: on)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 58)
                        .background(on ? Palette.palmSoft : Palette.card, in: shape)
                        .overlay(shape.strokeBorder(on ? Palette.palm.edgeShade : Palette.edge, lineWidth: 2))
                        .contentShape(shape)
                    }
                    .buttonStyle(FlatPressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.todayRecord.night)
    }

    /// The du'a: a display panel with a tape label on its corner.
    private var dua: some View {
        VStack(spacing: 10) {
            Text(Copy.LastTen.dua)
                .font(Typo.naskh(28))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
                .lineSpacing(6)
            Text(Copy.LastTen.duaSource).font(Typo.caption).foregroundStyle(Palette.ink2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .panel(padding: 20)
        .overlay(alignment: .topLeading) {
            TapeLabel(text: Copy.LastTen.duaTag).padding(.leading, 18).offset(y: -11)
        }
    }
}

private extension NightDeed {
    var symbol: String {
        switch self {
        case .qiyam: return "moon.stars.fill"
        case .quran: return "book.fill"
        case .dua: return "sparkles"
        case .sadaqah: return "heart.fill"
        }
    }

    var color: Color {
        switch self {
        case .qiyam: return Palette.lilac
        case .quran: return Palette.saffron
        case .dua: return Palette.sky
        case .sadaqah: return Palette.red
        }
    }
}

/// The roof of Home's house on the last ten nights (the same houses, the same night). Four lanterns
/// hang over it, one for each deed of the night, and each lights when its deed is done: the dark
/// frame, with the lit frame showing through a soft pool around that lantern. Lit flames breathe.
struct LastTenPainting: View {
    let lit: Set<NightDeed>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Each deed's lantern, by its centre across the painting (0–1, left to right). The first deed
    /// hangs on the right, where an Arabic reader starts, as in the toggles below.
    private static let lanterns: [(deed: NightDeed, x: CGFloat)] = [
        (.sadaqah, 0.194), (.dua, 0.401), (.quran, 0.600), (.qiyam, 0.807),
    ]

    var body: some View {
        GeometryReader { g in
            let side = max(g.size.width, g.size.height)
            let origin = CGPoint(x: (g.size.width - side) / 2, y: (g.size.height - side) / 2)
            TimelineView(.animation(minimumInterval: 1 / 12, paused: reduceMotion || lit.isEmpty)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                ZStack {
                    layer(Art.lastTenDark, g.size)
                    ForEach(Array(Self.lanterns.enumerated()), id: \.offset) { i, lantern in
                        let on = lit.contains(lantern.deed)
                        let breath: Double = reduceMotion ? 1 : 0.9 + 0.1 * sin(t * (2.1 + Double(i) * 0.37) + Double(i) * 1.7)
                        layer(Art.lastTenLit, g.size)
                            .mask {
                                Ellipse()
                                    .frame(width: side * 0.26, height: side * 0.56)
                                    .position(x: origin.x + lantern.x * side, y: origin.y + 0.43 * side)
                                    .blur(radius: side * 0.035)
                            }
                            .opacity(on ? breath : 0)
                            .animation(.easeInOut(duration: 0.9), value: on)
                    }
                }
            }
        }
        // Painting coordinates, not reading order: an Arabic layout must not mirror the lanterns.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func layer(_ name: String, _ size: CGSize) -> some View {
        Image(name).resizable().scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
    }
}

/// The last ten nights in a row: a star for each odd night (when Laylat al-Qadr is sought), a dot
/// for each even one. A night lights saffron when one of its deeds was done; tonight is larger,
/// ringed until it lights.
struct NightBeads: View {
    let nights: ClosedRange<Int>
    let tonight: Int
    let lit: (Int) -> Bool

    var body: some View {
        HStack(spacing: 9) {
            ForEach(Array(nights), id: \.self) { n in
                let on = lit(n)
                let fill: Color = on ? Palette.saffron : Palette.ink3.opacity(n < tonight ? 0.6 : 0.25)
                let size: CGFloat = n == tonight ? 28 : 20
                ZStack {
                    if n % 2 == 1 {
                        StarShape().fill(n == tonight && !on ? .clear : fill)
                        if n == tonight && !on { StarShape().stroke(Palette.saffron, lineWidth: 2) }
                    } else {
                        Circle().fill(n == tonight && !on ? .clear : fill).padding(size * 0.22)
                        if n == tonight && !on { Circle().strokeBorder(Palette.saffron, lineWidth: 2).padding(size * 0.22) }
                    }
                }
                .frame(width: size, height: size)
                .shadow(color: Palette.saffron.opacity(on ? 0.5 : 0), radius: 5)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Copy.Season.night(n))
                .accessibilityValue(on ? Copy.Common.done : "")
            }
        }
        .animation(.easeInOut(duration: 0.6), value: nights.map(lit))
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
                .padding(.top, 14)
                .padding(.trailing, 100)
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
        .sticker(padding: 12)
        .overlay(alignment: .topLeading) { TapeLabel(text: Copy.Season.eidBody, angle: -3).padding(.leading, 14).offset(y: -10) }
        // Dates, a gift and a paper lantern sit on the card's corner.
        .overlay(alignment: .topTrailing) {
            Image(Art.cutEid).resizable().scaledToFit()
                .frame(width: 104)
                .padding(.trailing, 4)
                .offset(y: -44)
                .accessibilityHidden(true)
        }
    }
}
