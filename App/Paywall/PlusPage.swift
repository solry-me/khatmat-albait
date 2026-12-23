import SwiftUI
import WirdCore

/// The sky over the pages that offer Plus, by the real hour as Home's is (gpt v34). (24 Dec 2026, the owner's
/// own idea after 365 squares, a street of lit houses, coloured tiles and a reading room, each of which had to
/// be explained or left the page half empty: "maybe just the sky"; then "remove the sun and the moon".)
enum PlusSky: String {
    case day, golden, dusk, night

    init(_ phase: SkyPhase) {
        switch phase {
        case .day: self = .day
        case .golden: self = .golden
        case .sunset, .dawn: self = .dusk
        case .night: self = .night
        }
    }

    var isDark: Bool { self == .dusk || self == .night }
    var image: String { "sky-\(rawValue)" }
    /// The sky's own colour at its foot, for what shows past it when a sheet is pulled.
    var foot: Color {
        switch self {
        case .day: return Color(hex: 0xFFEDDB)
        case .golden: return Color(hex: 0xFCDB99)
        case .dusk: return Color(hex: 0x31142F)
        case .night: return Color(hex: 0x231A2E)
        }
    }
}

/// The two pages that offer Plus (what it brings, then how the trial goes and the price): the hour's sky, one
/// large headline, one soft card and the button.
struct PlusPage<Top: View, Card: View, Foot: View>: View {
    let headline: String
    var headlineSize: CGFloat = 46
    @ViewBuilder let top: Top
    /// Told how tall its rows can be.
    @ViewBuilder let card: (_ row: CGFloat) -> Card
    @ViewBuilder let foot: Foot
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let sky = PlusSky(model.skyPhase(system: scheme))
        Group {
            if typeSize.isAccessibilitySize {
                scrolling(sky)
            } else {
                // The tallest rows the phone has room for, so the page is full on every one of them; the prices
                // and the terms are never squeezed. Where even the shortest don't fit, the page scrolls.
                ViewThatFits(in: .vertical) {
                    page(sky, row: 92)
                    page(sky, row: 80)
                    page(sky, row: 68)
                    page(sky, row: 58)
                    page(sky, row: 48)
                    scrolling(sky)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Behind everything, never beside it: in one stack with the words, a painting taller than the screen
        // pushed the button off the bottom (seen on CI, 24 Dec 2026).
        .background {
            Color.clear.overlay(alignment: .top) { Image(sky.image).resizable().scaledToFill() }
                .clipped()
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
        .environment(\.skySurface, true)
        .environment(\.colorScheme, sky.isDark ? .dark : .light)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func scrolling(_ sky: PlusSky) -> some View {
        ScrollView { page(sky, row: 68) }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
    }

    private func page(_ sky: PlusSky, row: CGFloat) -> some View {
        let short = row < 66, large = typeSize.isAccessibilitySize
        return VStack(spacing: 0) {
            top
            Spacer(minLength: short ? 2 : 10).frame(maxHeight: 34)
            VStack(spacing: 0) {
                // On the orange of the late afternoon the lilac of «بلس» held only 3:1; this holds five.
                plusNamed(Copy.Paywall.title, plus: sky.isDark ? Palette.lilacInk : Color(hex: 0x3A2768))
                    .font(Typo.ui(15, .bold)).foregroundStyle(Palette.ink)
                Text(headline).font(Typo.display(short ? headlineSize * 0.76 : headlineSize)).foregroundStyle(Palette.ink)
                    .lineLimit(large ? nil : 1).minimumScaleFactor(large ? 1 : 0.6)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(ClosesSheet())
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Metrics.gutter)
            Spacer(minLength: short ? 8 : 18).frame(maxHeight: 40)
            card(row).padding(.horizontal, Metrics.gutter)
            Spacer(minLength: 14)
            foot
        }
    }
}

/// The card on Plus's sky: the app's plain white one by day, and at night a lighter pane of the sky itself.
/// (Clear glass with a bright rim came first; owner, 24 Dec 2026: "i want it glassy just too mach the vibe of
/// liquid glass but chill with it".)
private struct PlusCard: ViewModifier {
    let radius: CGFloat
    let chosen: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous), dark = scheme == .dark
        let day: Color = chosen ? Color(hex: 0xDCD0F1) : Color.white.opacity(0.95)
        let night: Color = chosen ? Color(hex: 0xBBA9E0).opacity(0.36) : Color.white.opacity(0.13)
        content.background {
            shape.fill(dark ? night : day)
                .shadow(color: Color(hex: 0x5A4220).opacity(dark ? 0 : 0.11), radius: 14, y: 5)
        }
    }
}

/// The sheet that offers Plus is the hour's sky, its handle included.
private struct PlusSheet: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let sky = PlusSky(model.skyPhase(system: scheme))
        content.paperSheet(sky.foot).preferredColorScheme(sky.isDark ? .dark : .light)
    }
}

extension View {
    func plusCard(radius: CGFloat = Metrics.heroRadius, chosen: Bool = false) -> some View {
        modifier(PlusCard(radius: radius, chosen: chosen))
    }
    func plusSheet() -> some View { modifier(PlusSheet()) }
}

/// One line of either page: a coloured icon, a name and a few words.
private struct PlusLine: View {
    let symbol: String, color: UInt32, name: String, about: String
    let row: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The icon, by the row's height.
    static func tile(_ row: CGFloat) -> CGFloat { min(54, row * 0.68) }

    var body: some View {
        let short = row < 66
        HStack(spacing: short ? 12 : 16) {
            IconTile(symbol: symbol, color: Color(hex: color), size: Self.tile(row))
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
            if FeatureFlags.lock { PlusLine(symbol: "lock.fill", color: 0xE08A62, name: Copy.Paywall.apps, about: Copy.Paywall.appsAbout, row: row) }
            PlusLine(symbol: "calendar.badge.checkmark", color: 0x7FB5AE, name: Copy.Paywall.forecast, about: Copy.Paywall.forecastAbout, row: row)
            PlusLine(symbol: "chart.bar.fill", color: 0x8CC79C, name: Copy.Paywall.rhythm, about: Copy.Paywall.rhythmAbout, row: row)
            PlusLine(symbol: "moon.fill", color: 0xEDB04A, name: Copy.Paywall.year, about: Copy.Paywall.yearAbout, row: row)
            PlusLine(symbol: "person.2.fill", color: 0xBBA9E0, name: Copy.Paywall.houses, about: Copy.Paywall.housesAbout, row: row)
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
                PlusLine(symbol: step.symbol, color: Self.colors[i % 3], name: step.when, about: step.what, row: row)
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

    private static let colors: [UInt32] = [0x7FB5AE, 0xEDB04A, 0xBBA9E0]
}
