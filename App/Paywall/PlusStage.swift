import SwiftUI
import WirdCore

/// The page that offers Plus, in setup and on its own: the neighbourhood at night with every house awake
/// (gpt v29), over what Plus brings, each with its own icon so it is understood before it is read. Free is one
/// house; Plus is the whole street lit. Always night, whatever the hour or theme, because it is the lamplight
/// that says it. Whatever the phone, the painting takes the height the words and the button leave. (Before: 365
/// squares on a white card, "it looks bad as a card in general"; then one door over three grey tiles; owner, 23
/// Dec 2026, who pointed to icons that "allude what they do".)
struct PlusStage<Top: View, Foot: View>: View {
    /// The foot is tall (the plans and the terms): on a short phone the benefits go two by two.
    var tallFoot = false
    @ViewBuilder let top: Top
    @ViewBuilder let foot: Foot
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false
    @State private var wordsHeight: CGFloat = 210
    @State private var footHeight: CGFloat = 180

    var body: some View {
        GeometryReader { geo in
            let full = geo.size.height + geo.safeAreaInsets.top
            let large = typeSize.isAccessibilitySize
            let hero = large ? 250 : max(190, full - wordsHeight - footHeight + 40)
            ZStack(alignment: .top) {
                street(width: geo.size.width, height: hero).offset(y: -geo.safeAreaInsets.top)
                if large {
                    ScrollView {
                        VStack(spacing: 20) {
                            Color.clear.frame(height: hero - geo.safeAreaInsets.top - 34)
                            words(dense: false)
                            foot
                        }
                        .padding(.bottom, 16)
                    }
                    .scrollIndicators(.hidden)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        words(dense: tallFoot && full < 720).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
                        foot.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { footHeight = $0 }
                    }
                }
                top
            }
        }
        .plainPage(dark: true)
        .environment(\.colorScheme, .dark)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            guard ScreenshotMode.screen == nil else { lit = true; return }
            withAnimation(.easeInOut(duration: reduceMotion ? 0.3 : 1.9).delay(0.35)) { lit = true }
        }
    }

    private func words(dense: Bool) -> some View {
        VStack(spacing: 12) {
            Text(Copy.Paywall.headline).font(Typo.display(30)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            PlusBenefits(dense: dense)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 16)
    }

    /// The street, its ground line just above the picture's foot. It starts dim and its lamps come on from the
    /// middle house outwards.
    private func street(width: CGFloat, height: CGFloat) -> some View {
        let ground = 0.82 * height
        let across = max(width, ground / (0.72 * 1.5))
        let picture = Image(Art.street).resizable()
            .frame(width: across, height: across * 1.5)
            .offset(x: (width - across) / 2, y: ground - 0.72 * across * 1.5)
        return ZStack(alignment: .topLeading) {
            picture.saturation(0.55).brightness(-0.2)
            picture.mask {
                RadialGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)],
                               center: UnitPoint(x: 0.5, y: 0.7), startRadius: 0, endRadius: lit ? height * 1.9 : 1)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
        // Its light on the ground, breathing as the light under Home's house does.
        .background(alignment: .bottom) {
            EllipticalGradient(stops: [.init(color: Color(hex: 0xC07A2C).opacity(0.5), location: 0),
                                       .init(color: Color(hex: 0x8A5230).opacity(0.18), location: 0.55),
                                       .init(color: .clear, location: 1)], center: .top)
                .frame(width: width * 1.6, height: 260)
                .breathes()
                .offset(y: 210)
                .opacity(lit ? 1 : 0)
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What Plus brings, a coloured icon to each.
private struct PlusBenefits: View {
    let dense: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Benefit: Identifiable {
        let symbol: String, color: UInt32, words: String
        var id: String { symbol }
    }

    private var all: [Benefit] {
        (FeatureFlags.lock ? [Benefit(symbol: "lock.fill", color: 0xE08A62, words: Copy.Paywall.benefitApps)] : [])
            + [Benefit(symbol: "door.left.hand.open", color: 0xEDB04A, words: Copy.Paywall.benefitDoors),
               Benefit(symbol: "calendar.badge.clock", color: 0x7FB5AE, words: Copy.Paywall.benefitForecast),
               Benefit(symbol: "chart.bar.fill", color: 0x8CC79C, words: Copy.Paywall.benefitRhythm),
               Benefit(symbol: "person.3.fill", color: 0xBBA9E0, words: Copy.Paywall.benefitCircles)]
    }

    var body: some View {
        if dense {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 8) {
                ForEach(all) { row($0, tile: 34, size: 13.5) }
            }
        } else {
            VStack(spacing: 10) {
                ForEach(all) { row($0, tile: all.count > 4 ? 40 : 44, size: 17) }
            }
            .padding(.horizontal, 10)
        }
    }

    private func row(_ item: Benefit, tile: CGFloat, size: CGFloat) -> some View {
        HStack(spacing: dense ? 9 : 14) {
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
