import SwiftUI
import WirdCore

/// The two pages that offer Plus (what it brings, then how the trial goes and the price): the painting, melting into
/// the app's own page as Home's does, one large headline, one card and the button.
///
/// What it is given, and each way it can be laid out, is held as `AnyView`, one word long. Twelve whole pages with the
/// prices in each went by value through every layer of SwiftUI: more than the 1 MB of stack an iPhone's main thread has,
/// so opening Plus closed the app on the owner's phone and on no simulator, whose stack is 8 MB (25 Dec 2026; the
/// simulator's is now an iPhone's too: project.yml).
struct PlusPage: View {
    private let headline: String
    private let headlineSize: CGFloat
    private let headroom: CGFloat
    private let top: AnyView
    private let card: (_ row: CGFloat) -> AnyView
    private let foot: AnyView
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    /// `headroom`: more sky over the roofs, for what stands there (setup's own header). `top`: over the painting's sky.
    /// `card`: told how tall its rows can be.
    init(headline: String, headlineSize: CGFloat = 46, headroom: CGFloat = 0, @ViewBuilder top: () -> some View,
         @ViewBuilder card: @escaping (_ row: CGFloat) -> some View, @ViewBuilder foot: () -> some View) {
        self.headline = headline
        self.headlineSize = headlineSize
        self.headroom = headroom
        self.top = AnyView(top())
        self.card = { AnyView(card($0)) }
        self.foot = AnyView(foot())
    }

    var body: some View {
        let dark = model.skyPhase.isDark
        GeometryReader { geo in
            let width = geo.size.width
            // Scrolled, the prices are far enough down on a small phone without it.
            let scrolled = page(dark, width, painted: geo.size.height > 740, row: 68)
            Group {
                if typeSize.isAccessibilitySize {
                    scrolling(scrolled)
                } else {
                    // As tall rows as the phone has room for, so the page is full on every one of them; then a little
                    // less of the painting's sky. The prices and the terms are never squeezed: a small phone's price
                    // page does without the painting (never with half a door), and where even that doesn't fit, the
                    // page scrolls.
                    ViewThatFits(in: .vertical) {
                        page(dark, width, row: 92)
                        page(dark, width, row: 80)
                        page(dark, width, row: 70)
                        page(dark, width, row: 60)
                        page(dark, width, cut: 0.1, row: 60)
                        page(dark, width, cut: 0.1, row: 54)
                        page(dark, width, cut: 0.1, row: 48)
                        page(dark, width, painted: false, row: 80)
                        page(dark, width, painted: false, row: 68)
                        page(dark, width, painted: false, row: 58)
                        page(dark, width, painted: false, row: 48)
                        scrolling(scrolled)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { PlainPage(dark: dark) }
        .environment(\.skySurface, true)
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func scrolling(_ page: AnyView) -> AnyView {
        AnyView(ScrollView { page.pullsNoFurther() }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize))
    }

    /// `cut`: how much of the painting's sky is left out, of its height.
    private func page(_ dark: Bool, _ width: CGFloat, painted: Bool = true, cut: CGFloat = 0, row: CGFloat) -> AnyView {
        let short = row < 66, large = typeSize.isAccessibilitySize, height = PlusScene.height(width)
        return AnyView(VStack(spacing: 0) {
            top.frame(maxWidth: .infinity, minHeight: painted ? headroom + height * (PlusScene.foot - cut) : 0, alignment: .top)
            VStack(spacing: 0) {
                // On the sand by day the lilac of «بلس» held only 3.8:1; this holds seven.
                plusNamed(Copy.Paywall.title, plus: painted && !dark ? Color(hex: 0x3A2768) : Palette.lilacInk)
                    .font(Typo.ui(15, .bold)).foregroundStyle(Palette.ink)
                Text(headline).font(Typo.display(short ? max(min(28, headlineSize), headlineSize * 0.76) : headlineSize))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(large ? nil : 1).minimumScaleFactor(large ? 1 : 0.6)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(ClosesSheet())
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Metrics.gutter)
            Spacer(minLength: short ? 8 : 14).frame(maxHeight: 26)
            card(row).padding(.horizontal, Metrics.gutter)
            Spacer(minLength: 12)
            foot
        }
        .background(alignment: .top) {
            if painted { PlusScene(dark: dark, width: width).offset(y: headroom - height * cut) }
        })
    }
}

/// The lane of Home's house after sunset, its door open and the light falling out over the ground: the owner's own two
/// paintings (24 Dec 2026), which set how every other one is painted (gpt v37). After Maghrib the night, before it the
/// dusk. The ground goes on down the page and breathes, as Home's does ("they are quite bland with just the painting").
private struct PlusScene: View {
    let dark: Bool
    let width: CGFloat

    /// Where the ground under the door gives way to the headline, of the painting's height.
    static let foot: CGFloat = 0.89
    static func height(_ width: CGFloat) -> CGFloat { width * 857 / 1210 }

    var body: some View {
        let height = Self.height(width), moment = SkyMoment.still(dark ? .isha : .asr)
        ZStack(alignment: .top) {
            GroundFall(painting: .lane, moment: moment, from: height * 0.88)
            Image(dark ? Art.laneNight : Art.laneEvening).resizable()
                .frame(width: width, height: height)
                // The foot of the door's frame is at 87%: whole, then the ground is the page's own.
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.88),
                                             .init(color: .clear, location: 0.98)],
                                     startPoint: .top, endPoint: .bottom))
                // Its sky goes on above, behind the clock and past a page pulled down.
                .overlay(alignment: .top) { SkyAbove(painting: .lane, moment: moment, melt: 24) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The sheet that offers Plus is light or dark as the hour is, whatever the app's theme, its handle included.
private struct PlusSheet: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        let dark = model.skyPhase.isDark
        content.paperSheet(dark ? Palette.night : Palette.plainPage).preferredColorScheme(dark ? .dark : .light)
    }
}

extension View {
    /// Plus's cards: panes of glass over the painting's ground, as Home's are; the plan chosen is stained with lilac.
    func plusCard(radius: CGFloat = Metrics.heroRadius, chosen: Bool = false) -> some View {
        frosted(radius: radius, tint: chosen ? Color(light: 0xDCD0F1, 0.92, dark: 0xBBA9E0, 0.3) : nil)
    }
    func plusSheet() -> some View { modifier(PlusSheet()) }
}

/// One line of either page: an icon as settings have them (owner, 24 Dec 2026: "remove the colored background on
/// these icons, make them like the setting icons"), a name and a few words.
private struct PlusLine: View {
    let symbol: String, name: String, about: String
    let row: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The icon, by the row's height.
    static func tile(_ row: CGFloat) -> CGFloat { min(54, row * 0.68) }

    var body: some View {
        let short = row < 66
        HStack(spacing: short ? 12 : 16) {
            IconTile(symbol: symbol, size: Self.tile(row))
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(Typo.display(short ? 16 : 19)).foregroundStyle(Palette.ink)
                Text(about).font(Typo.ui(short ? 12.5 : 14)).foregroundStyle(Palette.inkSoft)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        // At the largest sizes the words are taller than the row, and one line ran into the next.
        .padding(.vertical, typeSize.isAccessibilitySize ? 9 : 0)
        .frame(minHeight: row)
        .accessibilityElement(children: .combine)
    }
}

/// What Plus brings. An icon to each, so it is understood before it is read.
struct PlusBenefits: View {
    let row: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            // With the lock there are five: they share the room of four.
            let row = FeatureFlags.lock ? max(48, self.row * 0.8) : self.row
            if FeatureFlags.lock { PlusLine(symbol: "lock.fill", name: Copy.Paywall.apps, about: Copy.Paywall.appsAbout, row: row) }
            PlusLine(symbol: "calendar.badge.checkmark", name: Copy.Paywall.forecast, about: Copy.Paywall.forecastAbout, row: row)
            PlusLine(symbol: "chart.bar.fill", name: Copy.Paywall.rhythm, about: Copy.Paywall.rhythmAbout, row: row)
            PlusLine(symbol: "moon.fill", name: Copy.Paywall.year, about: Copy.Paywall.yearAbout, row: row)
            PlusLine(symbol: "person.2.fill", name: Copy.Paywall.houses, about: Copy.Paywall.housesAbout, row: row)
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .plusCard()
    }
}

/// How it goes from here, a day at a time: free today, a reminder, then the price; or, with no trial, what is
/// paid and when. Six of the 32 apps looked at on 24 Dec 2026 show the trial this way (Opal, Headspace, Finch);
/// it answers the fear of forgetting before it is felt.
struct PlusSteps: View {
    struct Step: Identifiable {
        let symbol: String, when: String, what: String
        var id: String { symbol }
    }
    let steps: [Step]
    let row: CGFloat

    var body: some View {
        let row = min(self.row, 84), tile = PlusLine.tile(row)
        VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, step in
                PlusLine(symbol: step.symbol, name: step.when, about: step.what, row: row)
                    // One thread through the days, from icon to icon.
                    .background(alignment: .topLeading) {
                        if i < steps.count - 1 {
                            GeometryReader { geo in
                                Capsule().fill(Palette.ink.opacity(0.2))
                                    .frame(width: 4, height: max(0, geo.size.height - tile - 6))
                                    .offset(x: tile / 2 - 2, y: (geo.size.height + tile) / 2 + 3)
                            }
                        }
                    }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .plusCard()
    }
}
