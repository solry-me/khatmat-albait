import SwiftUI
import WirdCore

/// The page that offers Plus, in setup and on its own: the reading spot in the house's own majlis, the mushaf
/// open on its stand by the lamp and Fajr in the window (gpt v31), over what Plus brings on one card of glass,
/// each with its icon. The room's floor runs on under the cards, so the glass has its light to hold. Always
/// this hour, whatever the time or theme. (Before, 23 Dec 2026: 365 squares; a street of lit houses, "5 open
/// doors??? what exactly is it supposed to mean"; and solid coloured tiles, which "go against the glassy look".)
struct PlusPage<Top: View, Foot: View>: View {
    /// The foot is tall (the plans and the terms): the benefits stand closer, and two by two on a short phone.
    var tallFoot = false
    @ViewBuilder let top: Top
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
            let headline = scrolls ? 270 : full - wordsHeight - footHeight
            let dense = tallFoot && full < 720 && !typeSize.isAccessibilitySize
            ZStack(alignment: .top) {
                if scrolls {
                    ScrollView {
                        VStack(spacing: 0) {
                            // The painting and the page's name go up with the rest, so no words cross them.
                            top.padding(.top, geo.safeAreaInsets.top)
                                .frame(maxWidth: .infinity, minHeight: headline, alignment: .top)
                            measured(dense: dense)
                        }
                        .padding(.bottom, 16)
                        .background(alignment: .top) { room(width: geo.size.width, rug: headline) }
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea(edges: .top)
                } else {
                    room(width: geo.size.width, rug: headline).offset(y: -geo.safeAreaInsets.top)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        measured(dense: dense)
                    }
                    top
                }
            }
            .frame(width: geo.size.width)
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
            Text(Copy.Paywall.headline).font(Typo.display(tallFoot ? 27 : 30)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            PlusBenefits(dense: dense, close: tallFoot)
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
        .frame(width: width, alignment: .top)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The painting's own floor, sampled where it fades.
    private static var floor: UInt32 { 0x392220 }
}

extension View {
    /// A sheet that is always at night, its handle and what opens over it included.
    func nightSheet() -> some View { paperSheet(Palette.night).preferredColorScheme(.dark) }
}

/// What Plus brings, on glass, a coloured icon to each.
private struct PlusBenefits: View {
    let dense: Bool
    let close: Bool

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
        Group {
            if dense {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 8) {
                    ForEach(all) { row($0, tile: 32, size: 13) }
                }
            } else {
                let tight = close || all.count > 4
                VStack(spacing: tight ? 8 : 11) {
                    ForEach(all) { row($0, tile: tight ? 36 : 42, size: tight ? 16 : 17) }
                }
            }
        }
        .padding(.horizontal, dense ? 12 : 16)
        .padding(.vertical, dense ? 10 : 13)
        .frosted(radius: Metrics.heroRadius)
    }

    private func row(_ item: Benefit, tile: CGFloat, size: CGFloat) -> some View {
        HStack(spacing: dense ? 8 : 14) {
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
