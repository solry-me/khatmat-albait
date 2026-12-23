import SwiftUI
import WirdCore

/// The two pages that offer Plus (what it brings, then how the trial goes and the price): the reading spot in the house's own majlis, the mushaf
/// open on its stand by the lamp and Fajr in the window (gpt v31), over one card of glass. The room's floor runs on under the cards, so the glass has its light to hold. Always
/// this hour, whatever the time or theme. (Before, 23 Dec 2026: 365 squares; a street of lit houses, "5 open
/// doors??? what exactly is it supposed to mean"; and solid coloured tiles, which "go against the glassy look".)
struct PlusPage<Top: View, Card: View, Foot: View>: View {
    let headline: String
    /// The foot is tall (the plans and the terms): what stands over it is closer, and shorter on a small phone.
    var tallFoot = false
    @ViewBuilder let top: Top
    /// Told whether the phone is short.
    @ViewBuilder let card: (_ dense: Bool) -> Card
    @ViewBuilder let foot: Foot
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The lamp comes on as the page does.
    @State private var lit = false
    @State private var wordsHeight: CGFloat = 290
    @State private var footHeight: CGFloat = 130

    var body: some View {
        GeometryReader { geo in
            let full = geo.size.height + geo.safeAreaInsets.top
            // Words and terms are never squeezed: what doesn't fit under the least of the painting scrolls.
            let scrolls = typeSize.isAccessibilitySize || wordsHeight + footHeight + 160 > full
            // Where the headline starts, on the bare floor just under the rug.
            let start = scrolls ? 270 : full - wordsHeight - footHeight
            let dense = tallFoot && full < 720 && !typeSize.isAccessibilitySize
            Group {
                if scrolls {
                    ScrollView {
                        VStack(spacing: 0) {
                            // The painting and the page's name go up with the rest, so no words cross them.
                            top.padding(.top, geo.safeAreaInsets.top)
                                .frame(maxWidth: .infinity, minHeight: start, alignment: .top)
                            measured(dense: dense)
                        }
                        .padding(.bottom, 16)
                        .background(alignment: .top) { room(width: geo.size.width, rug: start) }
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea(edges: .top)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        measured(dense: dense)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    // Behind the words, never beside them: the room is taller than the screen, and in one stack
                    // with them it pushed the button off the bottom (seen on CI, 24 Dec 2026).
                    .background(alignment: .top) {
                        room(width: geo.size.width, rug: start).offset(y: -geo.safeAreaInsets.top)
                    }
                    .overlay(alignment: .top) { top }
                }
            }
        }
        .plainPage(dark: true)
        .environment(\.skySurface, true)
        .environment(\.colorScheme, .dark)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            guard ScreenshotMode.screen == nil else { lit = true; return }
            withAnimation(.easeInOut(duration: reduceMotion ? 0.3 : 1.9).delay(0.35)) { lit = true }
        }
    }

    /// The words and the foot at their own full height, whatever room is offered.
    @ViewBuilder private func measured(dense: Bool) -> some View {
        words(dense: dense).fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
        foot.fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footHeight = $0 }
    }

    private func words(dense: Bool) -> some View {
        VStack(spacing: tallFoot ? 8 : 12) {
            Text(headline).font(Typo.display(tallFoot ? 27 : 32)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            card(dense)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, tallFoot ? 14 : 20)
    }

    /// The room, the rug's near edge at `rug`; a taller space shows more of the window, a shorter one less.
    private func room(width: CGFloat, rug: CGFloat) -> some View {
        // In the painting (2:3): the rug ends 74.5% of the way down, and the lamp stands here.
        let edge: CGFloat = 0.745, lamp = UnitPoint(x: 0.69, y: 0.655)
        let across = max(width, rug / (edge * 1.5)), tall = across * 1.5
        let picture = Image(Art.reading).resizable().frame(width: across, height: tall)
        return VStack(spacing: 0) {
            ZStack {
                picture.saturation(0.7).brightness(-0.12)
                picture.mask {
                    RadialGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)],
                                   center: lamp, startRadius: 0, endRadius: lit ? tall * 1.4 : 1)
                }
            }
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.84), .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            // The floor goes on in its own colour, breathing, until it is the page.
            .background(alignment: .bottom) { Color(hex: Self.floor).frame(height: tall * 0.2) }
            LinearGradient(colors: [Color(hex: Self.floor), Palette.night], startPoint: .top, endPoint: .bottom)
                .frame(width: across, height: 420)
                .breathes()
        }
        .offset(y: rug - edge * tall)
        // From one page to the next the room moves with the words.
        .animation(lit && !reduceMotion ? .smooth(duration: 0.5) : nil, value: rug)
        .frame(width: width, alignment: .top)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The painting's own floor, sampled where it fades.
    private static var floor: UInt32 { 0x392220 }
}

/// The glass of Plus's cards: lighter than the app's night frost, which came out as a solid dark card here.
enum PlusGlass { static let clear = Color.white.opacity(0.13), chosen = Palette.lilac.opacity(0.42) }

extension View {
    /// A sheet that is always at night, its handle and what opens over it included.
    func nightSheet() -> some View { paperSheet(Palette.night).preferredColorScheme(.dark) }
}

/// What Plus brings, on glass, a coloured icon to each.
struct PlusBenefits: View {

    private struct Benefit: Identifiable {
        let symbol: String, color: UInt32, words: String
        var id: String { symbol }
    }

    private var all: [Benefit] {
        (FeatureFlags.lock ? [Benefit(symbol: "lock.fill", color: 0xE08A62, words: Copy.Paywall.benefitApps)] : [])
            + [Benefit(symbol: "calendar.badge.checkmark", color: 0x7FB5AE, words: Copy.Paywall.benefitForecast),
               Benefit(symbol: "chart.bar.fill", color: 0x8CC79C, words: Copy.Paywall.benefitRhythm),
               Benefit(symbol: "moon.fill", color: 0xEDB04A, words: Copy.Paywall.benefitYear),
               Benefit(symbol: "person.2.fill", color: 0xBBA9E0, words: Copy.Paywall.benefitCircles)]
    }

    var body: some View {
        let tight = all.count > 4
        VStack(spacing: tight ? 8 : 11) {
            ForEach(all) { row($0, tile: tight ? 36 : 42, size: tight ? 16 : 17) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frosted(radius: Metrics.heroRadius, tint: PlusGlass.clear)
    }

    private func row(_ item: Benefit, tile: CGFloat, size: CGFloat) -> some View {
        HStack(spacing: 14) {
            IconTile(symbol: item.symbol, color: Color(hex: item.color), size: tile)
            Text(item.words).font(Typo.display(size)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)       // Baloo sits high in its line box
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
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
    let dense: Bool

    var body: some View {
        let disc: CGFloat = dense ? 28 : 38
        VStack(alignment: .leading, spacing: dense ? 8 : 14) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, step in
                HStack(spacing: dense ? 10 : 14) {
                    Image(systemName: step.symbol)
                        .font(.system(size: disc * 0.42, weight: .semibold))
                        .foregroundStyle(i == 0 ? Palette.onAccent : Palette.ink)
                        .frame(width: disc, height: disc)
                        .background(i == 0 ? Palette.lilacButton : Self.quiet, in: Circle())
                    words(step)
                    Spacer(minLength: 0)
                }
                // One thread through the days, behind the discs.
                .background(alignment: .topLeading) {
                    if i < steps.count - 1 {
                        GeometryReader { geo in
                            Self.quiet.frame(width: 3, height: geo.size.height + (dense ? 8 : 14))
                                .offset(x: disc / 2 - 1.5, y: geo.size.height / 2)
                        }
                    }
                }
                .zIndex(Double(-i))
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, dense ? 10 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frosted(radius: Metrics.heroRadius, tint: PlusGlass.clear)
    }

    @ViewBuilder private func words(_ step: Step) -> some View {
        let when = Text(step.when).font(Typo.display(dense ? 15 : 17)).foregroundStyle(Palette.ink)
        let what = Text(step.what).font(Typo.ui(dense ? 12.5 : 13.5)).foregroundStyle(Palette.inkSoft)
        if dense {
            HStack(alignment: .firstTextBaseline, spacing: 8) { when.fixedSize(); what.fixedSize(horizontal: false, vertical: true) }
        } else {
            VStack(alignment: .leading, spacing: 0) { when; what }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Solid, so the thread doesn't show through a disc.
    private static let quiet = Color(hex: 0x5B4A4C)
}
