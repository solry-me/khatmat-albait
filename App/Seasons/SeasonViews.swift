import SwiftUI
import WirdCore

/// Home card during the last ten nights.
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
                Text(verbatim: "\(done.ar)/\(NightDeed.allCases.count.ar)")
                    .font(Typo.display(15)).foregroundStyle(Palette.onAccent)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Palette.saffron, in: Capsule())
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

/// The last ten nights page, always in the night theme: the painting, tonight's number, the nights
/// as lanterns (a night's lantern lights when one of its deeds is done), tonight's deeds and the du'a.
struct LastTenView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let tonight: Int? = { if case let .ramadan(_, _, t?) = model.season { return t } else { return nil } }()
        ScrollView {
            VStack(spacing: 0) {
                // The painting, its foot melting into the night page. Nothing is written over it.
                Image(Art.lastTen).resizable().scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .frame(height: 290, alignment: .top)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 10) {
                        Text(tonight.map(Copy.Season.night) ?? Copy.LastTen.title)
                            .font(Typo.display(40)).foregroundStyle(Palette.ink)
                        if model.season.isOddLastTenNight {
                            Badge(text: Copy.Season.maybeQadr, icon: "sparkles")
                        }
                    }
                    if let tonight {
                        Text(Copy.LastTen.lanternsNote).font(Typo.caption).foregroundStyle(Palette.ink2)
                        NightLanterns(nights: 21...max(21, ramadanLength), tonight: tonight, lit: { isLit($0, tonight: tonight) })
                            .padding(.top, 18)
                    }
                    deeds.padding(.top, 26)
                    dua.padding(.top, 32)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, -14)
                .padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDragIndicator(.visible)
    }

    private var ramadanLength: Int {
        if case let .ramadan(_, length, _) = model.season { return length }
        return 30
    }

    /// A night's lantern is lit when one of its deeds was done. Deeds are kept on the day whose
    /// evening the night falls in, which is as far from today as the night is from tonight.
    private func isLit(_ night: Int, tonight: Int) -> Bool {
        if night > tonight { return false }
        if night == tonight { return !model.todayRecord.night.isEmpty }
        return model.state.days[model.today.adding(days: night - tonight)]?.night.isEmpty == false
    }

    /// Tonight's four deeds: flat toggles (outlined; filled and ticked when done).
    private var deeds: some View {
        let done = model.todayRecord.night
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(Copy.LastTen.deedsTitle).font(Typo.display(18)).foregroundStyle(Palette.ink)
                Spacer()
                Text(verbatim: "\(done.count.ar)/\(NightDeed.allCases.count.ar)")
                    .font(Typo.display(15)).foregroundStyle(Palette.saffron)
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
                            ZStack {
                                Circle().strokeBorder(on ? Palette.saffron : Palette.ink3, lineWidth: 2)
                                if on {
                                    Circle().fill(Palette.saffron)
                                    Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy))
                                        .foregroundStyle(Palette.onAccent)
                                }
                            }
                            .frame(width: 24, height: 24)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 58)
                        .background(on ? Palette.saffronSoft : Palette.card, in: shape)
                        .overlay(shape.strokeBorder(on ? Palette.saffron : Palette.edge, lineWidth: 2))
                        .contentShape(shape)
                    }
                    .buttonStyle(DeedPressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.todayRecord.night)
    }

    /// The du'a: a display panel (outlined, not raised) with a tape label on its corner.
    private var dua: some View {
        VStack(spacing: 10) {
            Text(Copy.LastTen.dua)
                .font(Typo.naskh(28))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
                .lineSpacing(6)
            Text(Copy.LastTen.duaSource).font(Typo.caption).foregroundStyle(Palette.ink2)
        }
        .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).strokeBorder(Palette.edge, lineWidth: 2))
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

private struct DeedPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// The last ten nights as lanterns hanging from one line. A night's lantern lights when one of its
/// deeds is done, so the nights already kept glow; tonight's is a little larger, its number in
/// saffron. Odd nights, when Laylat al-Qadr is sought, hang lower.
struct NightLanterns: View {
    let nights: ClosedRange<Int>
    let tonight: Int
    let lit: (Int) -> Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(nights), id: \.self) { n in
                let on = lit(n)
                VStack(spacing: 4) {
                    // One painted lantern for all: the even nights lose the top of their chain, so
                    // they hang higher from the same line.
                    Image(Art.cutLantern).resizable().scaledToFit()
                        .frame(width: 30, height: 88)
                        .frame(height: n % 2 == 1 ? 88 : 70, alignment: .bottom)
                        .clipped()
                        .colorMultiply(on ? .white : Color(white: 0.42))
                        .saturation(on ? 1 : 0.4)
                        .shadow(color: Color(hex: 0xFFC46B).opacity(on ? 0.85 : 0), radius: 9)
                        .scaleEffect(n == tonight ? 1.1 : 1, anchor: .top)
                    Text(n.ar)
                        .font(Typo.display(13))
                        .foregroundStyle(n == tonight ? Palette.saffron : (on ? Palette.ink2 : Palette.ink3))
                        .padding(.top, n == tonight ? 8 : 0)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Copy.Season.night(n))
                .accessibilityValue(on ? Copy.Common.done : "")
            }
        }
        .background(alignment: .top) { Rectangle().fill(Palette.line).frame(height: 2) }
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
                        Text((i + 1).ar)
                            .font(Typo.display(17))
                            .foregroundStyle(on ? Palette.onAccent : Palette.ink2)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(on ? Palette.saffron : Palette.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(on ? Palette.saffron.edgeShade : Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: on ? [] : [5, 4])))
                    }
                    .buttonStyle(StepButtonStyle(radius: 14))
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
