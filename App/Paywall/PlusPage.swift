import SwiftUI
import WirdCore

// What the page that offers Plus is made of (`PaywallView`): its painting, its cards and their lines.

/// The lane of Home's house, its door open and the light falling out over the ground: the owner's own two paintings
/// (gpt v37), which set how every other one is painted. After Maghrib the night, before it the dusk. The ground goes on
/// down the page and breathes, as Home's does.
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
/// what slides past goes behind the house, not across its door.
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
        content.paperSheet(dark ? Palette.night : Palette.plainPage).sheetLight(dark: dark)
    }
}

extension View {
    /// Plus's cards: panes of glass over the painting's ground, as Home's are; the plan chosen is stained with lilac.
    func plusCard(radius: CGFloat = Metrics.heroRadius, chosen: Bool = false) -> some View {
        frosted(radius: radius, tint: chosen ? Color(light: 0xDCD0F1, 0.92, dark: 0xBBA9E0, 0.3) : nil)
    }
    func plusSheet() -> some View { modifier(PlusSheet()) }
}

/// One line of either card: an icon as settings have them, a name and a few words. As tall as there is room for, within
/// reason.
private struct PlusLine: View {
    let symbol: String, name: String, about: String
    let short: Bool
    /// The window an iPad gives an iPhone app, shorter than any phone's: the words close up, or the prices go under the
    /// button.
    let tight: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    static func tile(_ short: Bool) -> CGFloat { short ? 34 : 48 }

    var body: some View {
        HStack(spacing: short ? 12 : 16) {
            IconTile(symbol: symbol, size: Self.tile(short))
            VStack(alignment: .leading, spacing: tight ? -4 : 0) {
                Text(name).font(Typo.display(short ? 16 : 19)).foregroundStyle(Palette.ink)
                Text(about).font(Typo.ui(short ? 12.5 : 14)).foregroundStyle(Palette.ink2)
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

/// What Plus brings, in one card: an icon and a name to each. (With a line under every name it was ten lines to read; with
/// no card the names hung loose on the ground: "that looked better as a card".)
struct PlusBenefits: View {
    let short: Bool, tight: Bool
    /// Not once the page has gone on to the prices, where nobody sees it.
    let plays: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            #if LOCK
            if FeatureFlags.lock {
                AppsWaiting(short: short, plays: plays).padding(.top, short ? 4 : 6)
                RowDivider().padding(.top, short ? 10 : 12).padding(.bottom, short ? 2 : 6)
                PlusBenefit(symbol: "lock.fill", name: Copy.Paywall.apps, short: short, tight: tight)
                PlusBenefit(symbol: "clock.fill", name: Copy.Lock.prayersTitle, short: short, tight: tight)
            }
            #endif
            PlusBenefit(symbol: "person.2.fill", name: Copy.Paywall.houses, short: short, tight: tight)
            PlusBenefit(symbol: "calendar", name: Copy.Paywall.year, short: short, tight: tight)
        }
        .padding(.horizontal, 18).padding(.vertical, tight ? 6 : 12)
        .plusCard()
    }
}

/// One thing Plus brings: its picture and its name. The lock's own page says the lock's as this list does.
struct PlusBenefit: View {
    let symbol: String, name: String
    var short = false, tight = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: short ? 12 : 16) {
            Image(systemName: symbol).font(.system(size: short ? 18 : 22, weight: .semibold))
                .frame(width: short ? 28 : 34)
                .accessibilityHidden(true)
            Text(name).font(Typo.display(short ? 18 : 21))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Palette.ink)
        .multilineTextAlignment(.leading)
        // As `PlusLine`: at the largest sizes a name takes two lines, and ran into the next.
        .padding(.vertical, typeSize.isAccessibilitySize ? 9 : 0)
        .frame(minHeight: tight ? 34 : short ? 36 : 44, maxHeight: typeSize > .xLarge ? .infinity : 60)
        .accessibilityElement(children: .combine)
    }
}

#if LOCK
/// What Plus is, seen before it is read: someone's apps wait behind frosted glass while the day's bar fills; it is full, and
/// the glass clears. The lock's own page does the same, larger (`LockScene`).
private struct AppsWaiting: View {
    let short: Bool, plays: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var read = LockDay.begun
    @State private var clear = false

    var body: some View {
        let side: CGFloat = short ? 42 : 54, tall = side + 24
        VStack(spacing: short ? 8 : 10) {
            BehindGlass(clear: clear, heart: tall / 2, tint: (scheme == .dark ? Palette.night : Palette.card).opacity(0.3)) { frosted in
                HStack(spacing: 0) {
                    ForEach([0, 4, 2, 3], id: \.self) { AppTile(kind: $0, side: side, frosted: frosted).frame(maxWidth: .infinity) }
                }
                .frame(height: tall)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                Image(systemName: "lock.fill").font(.system(size: side * 0.4, weight: .bold)).foregroundStyle(Palette.ink)
                    .frame(width: side * 0.86, height: side * 0.86)
                    .background { Circle().fill(Palette.card).shadow(color: .black.opacity(0.2), radius: 6, y: 3) }
                    // It goes as the glass clears from under it.
                    .scaleEffect(clear ? 0.001 : 1)
            }
            Capsule().fill(Palette.ink.opacity(0.16))
                .overlay(alignment: .leading) {
                    GeometryReader { g in Capsule().fill(read >= 1 ? Palette.palm : Palette.saffron).frame(width: g.size.width * read) }
                }
                .frame(height: 6)
                .padding(.horizontal, 6)
            if !short {
                Text(clear ? Copy.Paywall.appsOpen : Copy.Paywall.appsWait).font(Typo.captionBold).foregroundStyle(Palette.ink)
                    .takesTurns(clear)
            }
        }
        .accessibilityHidden(true)      // the first line under it says it
        .task(id: plays) { if plays { await LockDay.play(read: $read, clear: $clear) } }
    }
}
#endif

/// How it goes from here, a day at a time: free today, a reminder, then the price; or, with no trial, what is paid and
/// when. It answers the fear of forgetting before it is felt.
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

/// Text with the word «بلس» in Plus's own colour: Plus is marked by its name, never by a "+", which says "add".
func plusNamed(_ string: String, plus colour: Color = Palette.lilacInk) -> Text {
    var line = AttributedString(string)
    if let plus = line.range(of: Copy.Paywall.plusShort) {
        line[plus].swiftUI.foregroundColor = colour
    }
    return Text(line)
}
