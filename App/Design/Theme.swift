import SwiftUI
import UIKit
import WirdCore

// Design language «نجد»: the warmth of an old Najdi home. Mud-plaster sand, painted-door colours
// (Sadu red, Najdi blue, saffron, palm), illustrated family and places, and tactile UI: raised
// "step" buttons, sticker cards with a hard edge, dashed cards for what's still to do.
// Illustrations are generated with gpt-image (design/illustrations/gpt) and built into the asset
// catalog by scripts/build_illustrations.py.

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) { self = Color(UIColor(hex: hex, alpha: alpha)) }

    /// A colour that adapts to light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }

    /// A fill that is pale on purpose, and the firmer one iOS's Increase Contrast asks for.
    init(light: UInt32, dark: UInt32, firmLight: UInt32, firmDark: UInt32) {
        self = Color(UIColor { traits in
            let firm = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark { return UIColor(hex: firm ? firmDark : dark) }
            return UIColor(hex: firm ? firmLight : light)
        })
    }

    /// A see-through colour that adapts to light and dark mode.
    init(light: UInt32, _ lightAlpha: CGFloat, dark: UInt32, _ darkAlpha: CGFloat) {
        self = Color(UIColor {
            $0.userInterfaceStyle == .dark ? UIColor(hex: dark, alpha: darkAlpha) : UIColor(hex: light, alpha: lightAlpha)
        })
    }

    /// The outline of a control filled with this colour: ink by day; at night a slightly deeper shade
    /// of the colour itself (a grey line around a saffron button looks pasted on).
    var edgeShade: Color { shade(0.78) }

    /// The hard step under a raised control filled with this colour: ink by day; at night a much
    /// deeper shade of it, so the face and the step read as two parts (one moulded block otherwise).
    var stepShade: Color { shade(0.5) }

    private func shade(_ k: CGFloat) -> Color {
        let base = UIColor(self)
        return Color(UIColor { traits in
            guard traits.userInterfaceStyle == .dark else { return UIColor(hex: 0x141414) }
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            guard base.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a) else { return UIColor(hex: 0x05080E) }
            return UIColor(red: r * k, green: g * k, blue: b * k, alpha: 1)
        })
    }
}

enum Palette {
    // «ختمة البيت» v3: clean cream pages, near-black ink and 2pt outlines with hard shadows,
    // muted earthy Najdi-door accents (mustard, brick, slate, sage).
    //
    // Night (v6, 23 Dec 2026, design/DARK.md): black and warm charcoal. The owner disliked v5's navy
    // too ("rethink it") and praised the sunset Home, where the painting falls to a black page. So
    // the page is black, the cards are charcoal with a little warmth and no hue of their own, and the
    // paintings bring all the colour. Text is warm ivory; the warm accents are lamplight, kept for
    // actions and the lit path. Depth comes from lighter faces, not lines.
    static let paper = Color(light: 0xFBF4E6, dark: 0x0B0A0A)
    /// A sheet over the app (the record, settings, the family forms): Apple's elevated background,
    /// a step lighter than the page at night.
    static let sheet = Color(light: 0xFBF4E6, dark: 0x151312)
    static let card = Color(light: 0xFFFCF5, dark: 0x1E1B1A)
    static let raised = Color(light: 0xFFFFFF, dark: 0x2B2725)
    static let ink = Color(light: 0x141414, dark: 0xF6EFE4)
    static let ink2 = Color(light: 0x4E4944, dark: 0xD6CFC5)
    /// Faint (days still to come, chevrons, an empty star): for marks and large text only, never small
    /// text. It holds 3:1 on a frosted card with the hour's light behind it, by day and at night.
    static let ink3 = Color(light: 0x6B645B, dark: 0xB3AAA0)
    /// Secondary text that sits straight on the sky wash, not on a card. By day the wash deepens
    /// towards the foot, where grey `ink2` sank to 2.5:1; softened ink holds 4.5:1 down there. At
    /// 80% the family's privacy line on the majlis rug was 4.3:1; 88% holds about 5.7 (r39 #6).
    static let inkSoft = Color(light: 0x141414, 0.88, dark: 0xD6CFC5, 1)
    /// An example in an empty text box: still lighter than typed text, but it is text, so it reads
    /// at 4.5:1 on a field's frosted face (8A847B measured 2.8:1 there; 67635B is the same grey-brown).
    static let placeholder = Color(light: 0x67635B, dark: 0xA39A8F)
    static let line = Color(light: 0xE6DCC9, dark: 0x2E2A27)
    /// Outlines of cards, tiles and neutral buttons: ink by day, a quiet plaster line at night.
    static let edge = Color(light: 0x141414, dark: 0x423C37)
    /// The outline of something you set or fill in, which must be seen even when empty: an empty
    /// tick ring, a switch that's off, a radio, a dashed day still to do. Ink by day; at night a
    /// light slate with at least 3:1 against the cards.
    static let controlEdge = Color(light: 0x141414, dark: 0x9A9087)
    /// What a chosen option stands on: soft saffron by day; at night a plain raised face, since a
    /// broad dark amber reads brown. The saffron outline and tick say "chosen" in both.
    static let chosen = Color(light: 0xF6E0B0, dark: 0x2B2725)
    /// The hard step under raised things: ink by day, a shadow darker than the page at night.
    static let lift = Color(light: 0x141414, dark: 0x050404)

    static let saffron = Color(light: 0xEDAA33, dark: 0xE6AE52)
    /// Soft fills carry `ink` (dark by day, cream at night), never `onAccent`.
    /// At night chosen is brighter, not coloured: a dark amber is brown (as the tab you're on, 23 Dec 2026).
    /// The firm pair goes only as far as a chosen card's small grey line still reads on it (4.7:1).
    static let saffronSoft = Color(light: 0xF6E0B0, dark: 0x4A443D, firmLight: 0xDEAA45, firmDark: 0x665D56)
    /// Error lines, the only text in red. By day they sit on the sky wash or a frosted card, where
    /// CC6047 measured 1.9–3:1; 743020 is the same brick hue, deep enough for 4.5:1 on the wash's
    /// middle (where the forms' errors fall) and 7:1 on a card.
    static let red = Color(light: 0x743020, dark: 0xD9907C)
    /// Red as words: a destructive action row (deleting your data, leaving the house, removing a
    /// member). Day `red` measured 2.6:1 on a settings card; this holds 4.7:1 there, and the night
    /// shade 5.4:1 on the navy card (`red`'s night shade was at the edge, 4.5:1).
    static let redInk = Color(light: 0x9C3522, dark: 0xE8A08C)
    static let blue = Color(light: 0x4F8396, dark: 0x93B4C3)
    static let palm = Color(light: 0x5B9A72, dark: 0x86C79A)
    /// The part of a card that is read (`ReadFill`), under ink.
    static let palmFill = Color(light: 0xCFE3CF, dark: 0x24402F)
    static let palmSoft = Color(light: 0xDDEBDD, dark: 0x1E3227)
    /// Palm for small marks by day (a bar's fill, a ring, a list's check): day palm measured
    /// 2–2.8:1 against a track or a pale row, this holds 3.5:1 or more. Fills and buttons keep palm.
    static let palmDeep = Color(light: 0x2F6E4B, dark: 0x86C79A)
    /// Plus's colour as text (the word «بلس» in the paywall's headline): deep enough to read on paper.
    /// Deepened from 6F5A9E, which measured 4.3–4.6:1 as a small name on the warm washes of
    /// Settings and the record (r31); this holds about 5.5:1 there and is still Plus's lilac.
    static let lilacInk = Color(light: 0x5E4A8E, dark: 0xB3A3D0)
    /// Plus's own button: its lilac, light enough for dark words (6:1).
    static let lilacButton = Color(light: 0xA893D6, dark: 0xBBA9E0)
    static let sky = Color(light: 0x9CC3D2, dark: 0x93B5C3)
    /// The milk in a card on a painted screen (`FrostedCard`): all there is between the words and the hour's
    /// colours, so as little as keeps the small grey text readable. By day that is 4.5:1 or more over the ground;
    /// at night it lies on `smoke`, for a sunset's orange is brighter than cream words can stand on.
    static let frost = Color(light: 0xFFFFFF, 0.44, dark: 0xFFFFFF, 0.075)
    static let smoke = Color(hex: 0x14110F, alpha: 0.58)
    /// The bright rim along a pane's top edge, fading down its sides, and the glow just inside it.
    static let rimTop = Color(light: 0xFFFFFF, 0.95, dark: 0xFFFFFF, 0.24)
    static let rimBottom = Color(light: 0xFFFFFF, 0.6, dark: 0xFFFFFF, 0.08)
    static let rimGlow = Color(light: 0xFFFFFF, 0.14, dark: 0xFFFFFF, 0.025)
    /// A second action's glass on the plain page and its cards: warm sand by day, a lifted ink at
    /// night. Clear glass vanished on a white card (owner, 21 Dec 2026: "buttons are a bit hard to
    /// see"); over a painted screen's sky they stay clear.
    /// Sand is 1.6:1 on a white card and 1.2:1 on the page; the firm pair holds 3:1 or more on both.
    static let control = Color(light: 0xDAC9A6, dark: 0x37322E, firmLight: 0x8C7848, firmDark: 0x6F665E)
    /// A small well inside a frosted card (a neutral icon tile, an empty tick, a quiet day).
    static let well = Color(light: 0x5A4220, 0.08, dark: 0xFFFFFF, 0.10)
    /// Opaque marks against frost and the calm page, or the reader and lock's teal cards.
    static let progressTrack = Color(light: 0x6B645B, dark: 0xABA298)
    static let progressTrackOnTeal = Color(light: 0x95B1A8, dark: 0x719189)
    /// Lighter by day, where the green is.
    static let saffronOnTeal = Color(light: 0xF2C36B, dark: 0xE6AE52)
    /// Deep amber for small marks and words that need saffron's meaning where saffron itself is too
    /// pale: reading under way, an action in a list. Lamplight at night. Bronze, not brown: at 0x7A4705
    /// it was dark enough to lose its gold (23 Dec 2026). 5.1:1 on a white card, 4.5 on the page and 3.1
    /// on the warmest frosted card. Where you are and what's chosen is said by brightness (`TabLabel`,
    /// `ListCheck`), not by this.
    static let amber = Color(light: 0xA05E00, dark: 0xF2C36B)
    /// Text drawn on saturated fills (always dark, in both themes).
    static let onAccent = Color(hex: 0x141414)
    /// The deep green of a mushaf's cover: the reader's card and the suras' names, the record's and the lock's.
    static let teal = Color(light: 0x205E51, dark: 0x1C463C)

    // Legacy names used across views.
    static var dawn: Color { saffron }
    static var gold: Color { Color(light: 0xB7791F, dark: 0xDAB170) }

    /// Sheets that are always at night (Last Ten, the paywall): the night page.
    static let nightHex: UInt32 = 0x0B0A0A
    static let night = Color(hex: nightHex)
    /// The plain page and its opaque cards, every screen without a painting (`PlainPage`): warm
    /// paper by day, the night's ink after Maghrib.
    /// By day a step darker than its cards, about as far as Revolut keeps the two apart (owner, 23 Dec 2026:
    /// "its very hard to tell where the card is on top of the white background"; at F4EFE7 the glass on it
    /// came out the page's own colour).
    static let pageHex: UInt32 = 0xE5DCCD
    static let plainPage = Color(hex: pageHex)
    static let plainCardNight = Color(hex: 0x1E1B1A)
    static let onNight = Color(hex: 0xFFF6E3)

    /// Mushaf page colours (independent of the app theme so the reader can be paper or night).
    static let pageInk = UIColor(hex: 0x1F1A15)
    static let pageNightInk = UIColor(hex: 0xEFE7D6)
    static let markerPaper = UIColor(hex: 0xA8772C)
    /// Small print beside the paper's gold (a page number between verses): the deep amber of the
    /// tab tint, 6.7:1 on the page where the gold is 3.4:1.
    static let markerPaperText = UIColor(hex: 0xA05E00)
    static let markerNight = UIColor(hex: 0xD9AE62)

    /// Member colours in circles (the painted-door palette).
    static let members: [Color] = ([0xEDAA33, 0x4F8396, 0xCC6047, 0x5B9A72, 0x8E7BB8, 0xD98C86, 0x5E9FA6, 0x8A5A3B] as [UInt32])
        .map { Color(hex: $0) }
    static func member(_ index: Int) -> Color { members[abs(index) % members.count] }
}

enum Typo {
    /// Baloo Bhaijaan 2: a round, heavy, friendly Arabic display face for headlines and numbers
    /// (OFL; static ExtraBold and SemiBold cut from the variable font).
    static func display(_ size: CGFloat, bold: Bool = true) -> Font {
        .custom(bold || boldText ? "BalooBhaijaan2-ExtraBold" : "BalooBhaijaan2-SemiBold", size: size, relativeTo: .title)
    }
    static func quran(_ size: CGFloat) -> Font { .custom("AmiriQuran-Regular", size: size, relativeTo: .body) }
    /// Amiri for du'a lines (classical naskh).
    static func naskh(_ size: CGFloat) -> Font { .custom("Amiri-Bold", size: size, relativeTo: .title) }
    // IBM Plex Sans Arabic for UI text.
    static func ui(_ size: CGFloat, _ weight: Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        let cut = boldText ? Weight.bold : weight
        return .custom(cut.fontName, size: size, relativeTo: style)
    }
    /// iOS's Bold Text. It thickens the system's own face, never one asked for by name, so ours go to their boldest
    /// cut. Read as a view is drawn: switched while the app is open, a screen follows when it is next drawn.
    static var boldText: Bool {
        // UIKit answers on the main thread only, and a widget may be drawn on another.
        Thread.isMainThread && MainActor.assumeIsolated { UIAccessibility.isBoldTextEnabled }
    }
    enum Weight {
        case regular, medium, bold
        var fontName: String {
            switch self {
            case .regular: return "IBMPlexSansArabic-Regular"
            case .medium: return "IBMPlexSansArabic-Medium"
            case .bold: return "IBMPlexSansArabic-Bold"
            }
        }
    }
    /// Every screen's title (through ScreenHeader), one size across the app.
    static let screenTitle = display(28)
    // Asked anew each time, for Bold Text.
    static let title = ui(17, .bold, relativeTo: .headline)
    static var body: Font { ui(15) }
    static let bodyBold = ui(15, .bold)
    static var caption: Font { ui(12.5, relativeTo: .caption) }
    static let captionBold = ui(12.5, .bold, relativeTo: .caption)
    static var small: Font { ui(11, .medium, relativeTo: .caption2) }
    static let smallBold = ui(11, .bold, relativeTo: .caption2)

    /// Navigation bars use the same faces.
    static func applyUIKitAppearance() {
        // Before iOS 26 the tab bar brings a white panel of its own on some screens and not on others. The page
        // already runs on under the bar, clean (`tabBarScrim`), as it does under iOS 26's floating glass.
        if #unavailable(iOS 26.0) {
            let bar = UITabBarAppearance()
            bar.configureWithTransparentBackground()
            UITabBar.appearance().standardAppearance = bar
            UITabBar.appearance().scrollEdgeAppearance = bar
        }
        let title = UIFont(name: "BalooBhaijaan2-ExtraBold", size: 17) ?? .boldSystemFont(ofSize: 17)
        let large = UIFont(name: "BalooBhaijaan2-ExtraBold", size: 32) ?? .boldSystemFont(ofSize: 32)
        let nav = UINavigationBar.appearance()
        nav.titleTextAttributes = [.font: title]
        nav.largeTitleTextAttributes = [.font: large]
        // The tab bar keeps the system face: it is Apple's glass bar, and its labels are drawn for it.
    }
}

enum Metrics {
    static let gutter: CGFloat = 20
    static let cardRadius: CGFloat = 24
    static let heroRadius: CGFloat = 28
}

/// Generated illustrations in the asset catalog.
enum Art {
    /// The trail, moonlit (its path a little dim), and the same painting with the path in lamplight,
    /// shown along the path as far as the nights are kept (scripts/build_illustrations.py).
    static let lastTen = "scene-lastten"
    static let lastTenLit = "scene-lastten-lit"
    /// Home's house and its lane (the owner's own painting, scripts/build_village.py), one frame per prayer (see SkyMoment), plus the sky-only mask and the
    /// painted sun laid over it. `open`: the same frame with its door open, once today's reading is done (only
    /// the doorway differs, so the two blend cleanly).
    static func house(_ frame: SkyFrame, open: Bool = false) -> String {
        "scene-house-\(frame.rawValue)" + (open ? "-open" : "")
    }
    static let houseSky = "scene-house-sky"
    /// A lane of the same village with a door open in it, on the pages that offer Plus: the owner's own paintings (gpt v37).
    static let laneNight = "scene-lane-night"
    static let laneEvening = "scene-lane-evening"
    /// The strokes the ground is painted with, laid over the colour that goes on under a painting (scripts/build_grain.py).
    static let groundSand = "ground-sand"
    static let groundFloor = "ground-floor"
    static let sun = "sprite-sun"

    /// The family tab's painting in one prayer's light: inside the same house, its majlis (gpt v37). The roof is over us;
    /// in the back wall one window with open shutters shows the village's roofs and the hour's sky, and by day its light
    /// falls on the floor. The family's
    /// cushions are round the mushaf on the rug, and at Isha the lantern beside it is the room's
    /// only light.
    static func majlis(_ frame: SkyFrame) -> String { "scene-majlis-\(frame.rawValue)" }
    /// Its ceiling going on above the painting's top edge (scripts/build_ceiling.py).
    static func majlisAbove(_ frame: SkyFrame) -> String { "scene-majlis-above-\(frame.rawValue)" }

    /// A deed of the last ten nights in the app's one icon style: SF Symbols, or the app's own
    /// glyphs drawn in their weight where SF Symbols has nothing that means it (gpt v22, template
    /// images): the prayer rug, the mushaf (SF's book), raised palms, a hand offering coins.
    static func deedIcon(_ deed: NightDeed) -> String {
        switch deed {
        case .qiyam: return "glyph-qiyam"
        case .quran: return "book.closed.fill"
        case .dua: return "glyph-dua"
        case .sadaqah: return "glyph-sadaqah"
        }
    }
}

enum AvatarKind: String, CaseIterable, Identifiable {
    /// In the order they are shown wherever one is picked: the men, then the women, from the youngest to the eldest.
    case son, baba, jadd, daughter, mama, jaddah
    var id: String { rawValue }
    var asset: String { "avatar-\(rawValue)" }
    /// Who the picture shows, not a place in a family: a man living alone isn't «أب».
    var label: String {
        switch self {
        case .baba: return "رجل"
        case .mama: return "امرأة"
        case .son: return "ولد"
        case .daughter: return "بنت"
        case .jadd: return "جَدّ"
        case .jaddah: return "جَدّة"
        }
    }
}
