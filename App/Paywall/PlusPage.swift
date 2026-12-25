import SwiftUI
import WirdCore

// What the page that offers Plus is made of (`PaywallView`): its painting, its cards and their lines.

/// The lane of Home's house after sunset, its door open and the light falling out over the ground: the owner's own two
/// paintings (24 Dec 2026), which set how every other one is painted (gpt v37). After Maghrib the night, before it the
/// dusk. The ground goes on down the page and breathes, as Home's does ("they are quite bland with just the painting").
struct PlusScene: View {
    let dark: Bool
    let width: CGFloat

    /// Where the ground under the door gives way to the headline, of the painting's height; and where the painting itself
    /// begins to give way to the ground that goes on.
    static let foot: CGFloat = 0.89, melts: CGFloat = 0.88
    static func height(_ width: CGFloat) -> CGFloat { width * 857 / 1210 }

    var body: some View {
        let height = Self.height(width), moment = SkyMoment.still(dark ? .isha : .asr)
        ZStack(alignment: .top) {
            GroundFall(painting: .lane, moment: moment, from: height * Self.melts)
            // The foot of the door's frame is at 87%: whole, then the ground is the page's own.
            PlusHouse(dark: dark, width: width, whole: Self.melts, gone: 0.98)
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The painting and its sky, without its ground. Once more over the steps it can't be told from the one under them, and
/// what slides past goes behind the house: the headline and the card went across its door (the slow film, 25 Dec 2026).
struct PlusHouse: View {
    let dark: Bool
    let width: CGFloat
    /// Down to where it is whole and where it has gone, of its height. Over the steps it ends before the headline begins.
    var whole: CGFloat = 0.8, gone: CGFloat = PlusScene.melts

    var body: some View {
        Image(dark ? Art.laneNight : Art.laneEvening).resizable()
            .frame(width: width, height: PlusScene.height(width))
            .meltsAway(from: whole, to: gone)
            // Its sky goes on above, behind the clock and past a page pulled down. Here, so that both copies have it: the
            // one over the steps covered the soft join, and in setup a line stood across the sky under the clock.
            .overlay(alignment: .top) { SkyAbove(painting: .lane, moment: .still(dark ? .isha : .asr), melt: 24) }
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

/// One line of either card: an icon as settings have them (owner, 24 Dec 2026: "remove the colored background on
/// these icons, make them like the setting icons"), a name and a few words. As tall as there is room for, within reason.
private struct PlusLine: View {
    let symbol: String, name: String, about: String
    let short: Bool
    /// The window an iPad gives an iPhone app, shorter than any phone's: the words close up, or the prices went under the button.
    let tight: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    static func tile(_ short: Bool) -> CGFloat { short ? 34 : 48 }

    var body: some View {
        HStack(spacing: short ? 12 : 16) {
            IconTile(symbol: symbol, size: Self.tile(short))
            VStack(alignment: .leading, spacing: tight ? -4 : 0) {
                Text(name).font(Typo.display(short ? 16 : 19)).foregroundStyle(Palette.ink)
                Text(about).font(Typo.ui(short ? 12.5 : 14)).foregroundStyle(Palette.inkSoft)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        // At the largest sizes the words are taller than the row, and one line ran into the next.
        .padding(.vertical, typeSize.isAccessibilitySize ? 9 : 0)
        .frame(minHeight: tight ? 42 : short ? 46 : 54, maxHeight: typeSize > .xLarge ? .infinity : 84)
        .accessibilityElement(children: .combine)
    }
}

/// What Plus brings. An icon to each, so it is understood before it is read.
struct PlusBenefits: View {
    let short: Bool, tight: Bool

    var body: some View {
        VStack(spacing: 0) {
            if FeatureFlags.lock { PlusLine(symbol: "lock.fill", name: Copy.Paywall.apps, about: Copy.Paywall.appsAbout, short: short, tight: tight) }
            PlusLine(symbol: "calendar.badge.checkmark", name: Copy.Paywall.forecast, about: Copy.Paywall.forecastAbout, short: short, tight: tight)
            PlusLine(symbol: "chart.bar.fill", name: Copy.Paywall.rhythm, about: Copy.Paywall.rhythmAbout, short: short, tight: tight)
            PlusLine(symbol: "moon.fill", name: Copy.Paywall.year, about: Copy.Paywall.yearAbout, short: short, tight: tight)
            PlusLine(symbol: "person.2.fill", name: Copy.Paywall.houses, about: Copy.Paywall.housesAbout, short: short, tight: tight)
        }
        .padding(.horizontal, 18).padding(.vertical, tight ? 6 : 10)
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
    let short: Bool, tight: Bool

    var body: some View {
        let tile = PlusLine.tile(short)
        VStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, step in
                PlusLine(symbol: step.symbol, name: step.when, about: step.what, short: short, tight: tight)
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
        .padding(.horizontal, 18).padding(.vertical, tight ? 6 : 10)
        .plusCard()
    }
}

/// Text with the word «بلس» in Plus's own colour: Plus is marked by its name, not a glyph. A lilac
/// "+" tile stood for it, but a plus sign says "add" (owner, 19 Dec 2026: "whats that dumb plus sign").
func plusNamed(_ string: String, plus colour: Color = Palette.lilacInk) -> Text {
    var line = AttributedString(string)
    if let plus = line.range(of: Copy.Paywall.plusShort) {
        line[plus].swiftUI.foregroundColor = colour
    }
    return Text(line)
}
