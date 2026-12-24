import SwiftUI
import WirdCore

/// The two pages that offer Plus (what it brings, then how the trial goes and the price): the painting, melting into
/// the app's own page, one large headline, one card and the button.
struct PlusPage<Top: View, Card: View, Foot: View>: View {
    let headline: String
    var headlineSize: CGFloat = 46
    /// Sky left clear over the moons for what stands there (setup's own header).
    var headroom: CGFloat = 0
    /// Over the painting's sky.
    @ViewBuilder let top: Top
    /// Told how tall its rows can be.
    @ViewBuilder let card: (_ row: CGFloat) -> Card
    @ViewBuilder let foot: Foot
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let dark = model.skyPhase(system: scheme).isDark
        GeometryReader { geo in
            let width = geo.size.width
            // Scrolled, the prices are far enough down on a small phone without it.
            let scrolled = page(dark, width, shown: geo.size.height > 740 ? 0.66 : 0, row: 68)
            Group {
                if typeSize.isAccessibilitySize {
                    scrolling(scrolled)
                } else {
                    // As much of the painting and as tall rows as the phone has room for, so the page is full on every
                    // one of them; the prices and the terms are never squeezed. A small phone's price page does without
                    // the painting, and where even that doesn't fit, the page scrolls.
                    ViewThatFits(in: .vertical) {
                        page(dark, width, shown: 0.84, row: 92)
                        page(dark, width, shown: 0.84, row: 80)
                        page(dark, width, shown: 0.84, row: 70)
                        page(dark, width, shown: 0.84, row: 60)
                        page(dark, width, shown: 0.76, row: 60)
                        page(dark, width, shown: 0.66, row: 56)
                        page(dark, width, shown: 0.66, row: 48)
                        page(dark, width, shown: 0.56, row: 48)
                        page(dark, width, shown: 0, row: 58)
                        page(dark, width, shown: 0, row: 48)
                        scrolling(scrolled)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { PlainPage(dark: dark) }
        .environment(\.colorScheme, dark ? .dark : .light)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func scrolling(_ page: some View) -> some View {
        ScrollView { page }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
    }

    /// `shown`: how far down the painting goes before the headline.
    private func page(_ dark: Bool, _ width: CGFloat, shown: CGFloat, row: CGFloat) -> some View {
        let short = row < 66, large = typeSize.isAccessibilitySize
        return VStack(spacing: 0) {
            top.frame(maxWidth: .infinity, minHeight: shown > 0 ? headroom + PlusScene.height(width) * shown : 0, alignment: .top)
            VStack(spacing: 0) {
                plusNamed(Copy.Paywall.title, plus: Palette.lilacInk)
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
            if shown > 0 { PlusScene(dark: dark, width: width, shown: shown).offset(y: headroom) }
        }
    }
}

/// «لتكتمل ختمتك», painted: over Home's own house the moon grows from a crescent on the right until it is complete, the
/// word Arabic has for a full moon and a finished khatmah alike, and month follows month (gpt v35). After Maghrib the
/// night, before it the evening: there is no daylight in which nine moons show.
///
/// (Owner, 24 Dec 2026, after 365 squares, a street of lit houses, coloured tiles, a reading room and a bare sky:
/// "a painting would look nice, but we need a good painting".)
private struct PlusScene: View {
    let dark: Bool
    let width: CGFloat
    let shown: CGFloat

    static func height(_ width: CGFloat) -> CGFloat { width * 2 / 3 }

    var body: some View {
        Image(dark ? Art.moonsNight : Art.moonsEvening).resizable()
            .frame(width: width, height: Self.height(width))
            // The lowest crescents stand whole however little shows (down to 46%).
            .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: max(0.46, shown - 0.12)),
                                         .init(color: .clear, location: min(1, shown + 0.1))],
                                 startPoint: .top, endPoint: .bottom))
            // Its sky goes on above, behind the clock and past a page pulled down.
            .background(alignment: .top) {
                Color(hex: dark ? 0x160B1F : 0x8C6797).frame(height: SkyAbove.height).offset(y: 0.5 - SkyAbove.height)
            }
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The sheet that offers Plus is light or dark as the hour is, whatever the app's theme, its handle included.
private struct PlusSheet: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let dark = model.skyPhase(system: scheme).isDark
        content.paperSheet(dark ? Palette.night : Palette.plainPage).preferredColorScheme(dark ? .dark : .light)
    }
}

extension View {
    /// Plus's cards: the app's own, and lilac for the plan chosen.
    func plusCard(radius: CGFloat = Metrics.heroRadius, chosen: Bool = false) -> some View {
        frosted(radius: radius, tint: chosen ? Color(light: 0xDCD0F1, dark: 0x443A5C) : nil)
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
