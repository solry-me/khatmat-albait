import SwiftUI
import WirdCore

/// The sky over the pages that offer Plus, by the real hour as Home's is (gpt v34): the sun by day, the
/// crescent at night. (Owner, 24 Dec 2026: "maybe just the sky with a sun or a moon?", after 365 squares, a
/// street of lit houses, coloured tiles and a reading room, each of which had to be explained or left the page
/// half empty.)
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
    var sky: String { "sky-\(rawValue)" }
    var orb: String { isDark ? "orb-moon" : "orb-sun" }
    /// The sky's own colour at its foot, for what shows past it when a sheet is pulled.
    var foot: Color {
        switch self {
        case .day: return Color(hex: 0xFFEDDB)
        case .golden: return Color(hex: 0xFCDB99)
        case .dusk: return Color(hex: 0x31142F)
        case .night: return Color(hex: 0x231A2E)
        }
    }
    var glow: Color {
        switch self {
        case .day: return Color(hex: 0xFFF6D2)
        case .golden: return Color(hex: 0xFFE9A8)
        case .dusk: return Color(hex: 0xF2C8D8)
        case .night: return Color(hex: 0xBFD0F2)
        }
    }
}

/// The two pages that offer Plus (what it brings, then how the trial goes and the price): the hour's sky, its
/// sun or moon rising into place as the page opens, one headline, and glass.
struct PlusPage<Top: View, Card: View, Foot: View>: View {
    let headline: String
    /// The foot is tall (the plans and the terms): what stands over it is closer, and shorter on a small phone.
    var tallFoot = false
    @ViewBuilder let top: Top
    /// Told whether the phone is short.
    @ViewBuilder let card: (_ dense: Bool) -> Card
    @ViewBuilder let foot: Foot
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = ScreenshotMode.screen != nil
    @State private var swells = false
    @State private var wordsHeight: CGFloat = 350
    @State private var footHeight: CGFloat = 130

    /// The room the back button and the page's name take at the top.
    private static var bar: CGFloat { 64 }

    var body: some View {
        let phase = model.skyPhase(system: scheme), sky = PlusSky(phase)
        GeometryReader { geo in
            let inset = geo.safeAreaInsets.top, full = geo.size.height + inset
            // Between the bar and the headline stands the sun or the moon. Words and terms are never squeezed:
            // what leaves it no room scrolls.
            let room = full - wordsHeight - footHeight - inset - Self.bar
            let scrolls = typeSize.isAccessibilitySize || room < 84
            let dense = tallFoot && full < 720 && !typeSize.isAccessibilitySize
            Group {
                if scrolls {
                    ScrollView {
                        VStack(spacing: 0) {
                            top.frame(height: Self.bar, alignment: .top)
                            orb(sky, phase, room: 170).frame(height: 170)
                            measured(dense: dense)
                        }
                        .padding(.bottom, 16)
                    }
                    .scrollIndicators(.hidden)
                } else {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        measured(dense: dense)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .background(alignment: .top) {
                        orb(sky, phase, room: room).frame(height: room).padding(.top, Self.bar)
                            // From one page to the next it moves with the words.
                            .animation(risen && !reduceMotion ? .smooth(duration: 0.5) : nil, value: room)
                    }
                    .overlay(alignment: .top) { top }
                }
            }
            // Behind everything, never beside it: in one stack with the words, a painting taller than the screen
            // pushed the button off the bottom (seen on CI, 24 Dec 2026).
            .background(alignment: .top) {
                Image(sky.sky).resizable().scaledToFill()
                    .frame(width: geo.size.width, height: full + geo.safeAreaInsets.bottom, alignment: .top)
                    .clipped()
                    .offset(y: -inset)
                    .accessibilityHidden(true)
            }
        }
        .background { sky.foot.ignoresSafeArea() }
        .environment(\.skySurface, true)
        .environment(\.colorScheme, sky.isDark ? .dark : .light)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            guard ScreenshotMode.screen == nil else { return }
            withAnimation(reduceMotion ? .easeOut(duration: 0.3) : .smooth(duration: 1.5).delay(0.1)) { risen = true }
            if !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled { swells = true }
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
        VStack(spacing: tallFoot ? 10 : 14) {
            Text(headline).font(Typo.display(tallFoot ? 30 : 38)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            card(dense)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, tallFoot ? 14 : 22)
    }

    /// The sun or the crescent, as large as the room between the bar and the headline allows; its light breathes.
    private func orb(_ sky: PlusSky, _ phase: SkyPhase, room: CGFloat) -> some View {
        let side = min(250, room * 1.12)
        return Image(sky.orb).resizable()
            .frame(width: side, height: side)
            // Before sunrise the moon is the old one, lit from the other side.
            .scaleEffect(x: phase == .dawn ? -1 : 1)
            .background {
                RadialGradient(colors: [sky.glow.opacity(sky.isDark ? 0.34 : 0.75), sky.glow.opacity(0)],
                               center: .center, startRadius: 0, endRadius: side * 0.95)
                    .frame(width: side * 1.9, height: side * 1.9)
                    .scaleEffect(swells ? 1.14 : 0.94)
                    .animation(swells ? .easeInOut(duration: 5.2).repeatForever(autoreverses: true) : nil, value: swells)
            }
            .offset(y: risen ? 0 : 130)
            .opacity(risen ? 1 : 0)
            .frame(maxWidth: .infinity)
            // Its own picture, not reading order: a right-to-left page must not turn the crescent.
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The glass of Plus's cards. By day the app's own frost; at night a clearer pane, since the night's frost came
/// out as a solid dark card here.
private struct PlusGlass: ViewModifier {
    let radius: CGFloat
    let chosen: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let plain: Color? = dark ? Color.white.opacity(0.13) : nil
        content.frosted(radius: radius, tint: chosen ? Palette.lilacButton.opacity(dark ? 0.42 : 0.5) : plain)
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
    func plusGlass(radius: CGFloat = Metrics.heroRadius, chosen: Bool = false) -> some View {
        modifier(PlusGlass(radius: radius, chosen: chosen))
    }
    func plusSheet() -> some View { modifier(PlusSheet()) }
}

/// What Plus brings, on glass: a coloured icon to each, its name and a few words.
struct PlusBenefits: View {
    private struct Benefit: Identifiable {
        let symbol: String, color: UInt32, name: String, about: String
        var id: String { symbol }
    }

    private var all: [Benefit] {
        (FeatureFlags.lock ? [Benefit(symbol: "lock.fill", color: 0xE08A62, name: Copy.Paywall.apps, about: Copy.Paywall.appsAbout)] : [])
            + [Benefit(symbol: "calendar.badge.checkmark", color: 0x7FB5AE, name: Copy.Paywall.forecast, about: Copy.Paywall.forecastAbout),
               Benefit(symbol: "chart.bar.fill", color: 0x8CC79C, name: Copy.Paywall.rhythm, about: Copy.Paywall.rhythmAbout),
               Benefit(symbol: "moon.fill", color: 0xEDB04A, name: Copy.Paywall.year, about: Copy.Paywall.yearAbout),
               Benefit(symbol: "person.2.fill", color: 0xBBA9E0, name: Copy.Paywall.houses, about: Copy.Paywall.housesAbout)]
    }

    var body: some View {
        let tight = all.count > 4
        VStack(spacing: tight ? 10 : 18) {
            ForEach(all) { item in
                HStack(spacing: 14) {
                    IconTile(symbol: item.symbol, color: Color(hex: item.color), size: tight ? 40 : 46, round: true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.name).font(Typo.display(17)).foregroundStyle(Palette.ink)
                        Text(item.about).font(Typo.ui(13.5)).foregroundStyle(Palette.inkSoft)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .plusGlass()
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
        let disc: CGFloat = dense ? 28 : 42, gap: CGFloat = dense ? 8 : 14
        VStack(alignment: .leading, spacing: gap) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, step in
                HStack(spacing: dense ? 10 : 14) {
                    IconTile(symbol: step.symbol, color: Self.colors[i % 3], size: disc, round: true)
                    words(step)
                    Spacer(minLength: 0)
                }
                // One thread through the days, from disc to disc.
                .background(alignment: .topLeading) {
                    if i < steps.count - 1 {
                        GeometryReader { geo in
                            Capsule().fill(Palette.ink.opacity(0.22))
                                .frame(width: 3, height: max(0, geo.size.height + gap - disc))
                                .offset(x: disc / 2 - 1.5, y: (geo.size.height + disc) / 2)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, dense ? 10 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .plusGlass()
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

    private static let colors = [Color(hex: 0x7FB5AE), Color(hex: 0xEDB04A), Color(hex: 0xBBA9E0)]
}
