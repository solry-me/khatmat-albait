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
    // Night (v5, 17 Dec 2026, design/DARK.md): moonlit navy glass. The owner disliked v4's dusty slate
    // ("I don't like the color palette"); of four palettes shot side by side (slate, neutral glass,
    // midnight blue, warm umber) midnight blue won, pulled to about 216° so it never turns violet.
    // The page is the night sky of the paintings; the cards are frosted navy over it; the text is
    // warm ivory; the warm accents are lamplight, kept for actions and the lit path. Depth comes from lighter faces, not lines:
    // display cards have a quiet outline and no step at night, and only pressable things stand on a
    // step (see `StickerCard`, PRESSABLE.md).
    static let paper = Color(light: 0xFBF4E6, dark: 0x0B111C)
    /// A sheet over the app (the record, settings, the family forms): Apple's elevated background,
    /// a step lighter than the page at night.
    static let sheet = Color(light: 0xFBF4E6, dark: 0x131C2B)
    static let card = Color(light: 0xFFFCF5, dark: 0x1C2738)
    static let raised = Color(light: 0xFFFFFF, dark: 0x263347)
    static let plaster = Color(light: 0xEDE2CC, dark: 0x223044)
    static let ink = Color(light: 0x141414, dark: 0xF5EDDF)
    static let ink2 = Color(light: 0x5F5A54, dark: 0xC6C3BD)
    /// Faint (days still to come, chevrons, an empty star): darker by day than on paper, since it
    /// sits on frosted glass over a coloured sky now (GLASS.md); still lighter than ink2. It is for
    /// marks and large text only: 857C71 measured 2.9:1 on the cards over the day wash, under the 3:1
    /// a mark needs; 797167 (the same hue, a step darker) holds 3.3:1 or more. Small text takes ink2
    /// on a card and inkSoft on the wash, never ink3 (it can't reach 4.5:1 and stay faint).
    static let ink3 = Color(light: 0x797167, dark: 0xA3A19C)
    /// Secondary text that sits straight on the sky wash, not on a card. By day the wash deepens
    /// towards the foot, where grey `ink2` sank to 2.5:1; softened ink holds 4.5:1 down there. At
    /// 80% the family's privacy line on the majlis rug was 4.3:1; 88% holds about 5.7 (r39 #6).
    static let inkSoft = Color(light: 0x141414, 0.88, dark: 0xC6C3BD, 1)
    /// An example in an empty text box: still lighter than typed text, but it is text, so it reads
    /// at 4.5:1 on a field's frosted face (8A847B measured 2.8:1 there; 67635B is the same grey-brown).
    static let placeholder = Color(light: 0x67635B, dark: 0xA39D92)
    static let line = Color(light: 0xE6DCC9, dark: 0x2A374A)
    /// Outlines of cards, tiles and neutral buttons: ink by day, a quiet plaster line at night.
    static let edge = Color(light: 0x141414, dark: 0x3A4A60)
    /// The outline of something you set or fill in, which must be seen even when empty: an empty
    /// tick ring, a switch that's off, a radio, a dashed day still to do. Ink by day; at night a
    /// light slate with at least 3:1 against the cards.
    static let controlEdge = Color(light: 0x141414, dark: 0x8798B0)
    /// What a chosen option stands on: soft saffron by day; at night a plain raised face, since a
    /// broad dark amber reads brown. The saffron outline and tick say "chosen" in both.
    static let chosen = Color(light: 0xF6E0B0, dark: 0x263347)
    /// Outlines are 2 pt by day (the ink sticker line); at night a card is set apart by its lighter
    /// face, so its outline is quieter.
    static func outline(_ scheme: ColorScheme) -> CGFloat { scheme == .dark ? 1.5 : 2 }
    /// The hard step under raised things: ink by day, a shadow darker than the page at night.
    static let lift = Color(light: 0x141414, dark: 0x05080E)

    static let saffron = Color(light: 0xEDAA33, dark: 0xE2AD55)
    /// Soft fills carry `ink` (dark by day, cream at night), never `onAccent`.
    static let saffronSoft = Color(light: 0xF6E0B0, dark: 0x3A3226)
    /// Error lines, the only text in red. By day they sit on the sky wash or a frosted card, where
    /// CC6047 measured 1.9–3:1; 743020 is the same brick hue, deep enough for 4.5:1 on the wash's
    /// middle (where the forms' errors fall) and 7:1 on a card. Fills use `brick`.
    static let red = Color(light: 0x743020, dark: 0xD9907C)
    /// Sadu brick for solid tiles (the settings tile on Home).
    static let brick = Color(light: 0xCC6047, dark: 0xC27A66)
    static let redSoft = Color(light: 0xF3D9CF, dark: 0x3F2C2A)
    /// Red as words: a destructive action row (deleting your data, leaving the house, removing a
    /// member). Day `red` measured 2.6:1 on a settings card; this holds 4.7:1 there, and the night
    /// shade 5.4:1 on the navy card (`red`'s night shade was at the edge, 4.5:1).
    static let redInk = Color(light: 0x9C3522, dark: 0xE8A08C)
    static let blue = Color(light: 0x4F8396, dark: 0x93B4C3)
    static let blueSoft = Color(light: 0xDCE8EB, dark: 0x26333E)
    static let palm = Color(light: 0x5B9A72, dark: 0x80C5A1)
    static let palmSoft = Color(light: 0xDDEBDD, dark: 0x1A3430)
    /// Palm for small marks by day (a bar's fill, a ring, a list's check): day palm measured
    /// 2–2.8:1 against a track or a pale row, this holds 3.5:1 or more. Fills and buttons keep palm.
    static let palmDeep = Color(light: 0x2F6E4B, dark: 0x80C5A1)
    static let lilac = Color(light: 0x8E7BB8, dark: 0xB3A3D0)
    /// Plus's colour as text (the word «بلس» in the paywall's headline): deep enough to read on paper.
    /// Deepened from 6F5A9E, which measured 4.3–4.6:1 as a small name on the warm washes of
    /// Settings and the record (r31); this holds about 5.5:1 there and is still Plus's lilac.
    static let lilacInk = Color(light: 0x5E4A8E, dark: 0xB3A3D0)
    static let sky = Color(light: 0x9CC3D2, dark: 0x93B5C3)
    /// Glass (GLASS.md, after Revolut's look): the milk in a frosted card over the sky backdrop.
    static let frost = Color(light: 0xFFFCF5, 0.42, dark: 0x22324C, 0.5)
    /// The bright rim along a frosted card's top edge, fading down its sides.
    static let rimTop = Color(light: 0xFFFFFF, 0.9, dark: 0xFFFFFF, 0.22)
    static let rimBottom = Color(light: 0xFFFFFF, 0.25, dark: 0xFFFFFF, 0.05)
    /// A second action's glass on the plain page and its cards: warm sand by day, a lifted ink at
    /// night. Clear glass vanished on a white card (owner, 21 Dec 2026: "buttons are a bit hard to
    /// see"); over a painted screen's sky they stay clear.
    static let control = Color(light: 0xE9DFCE, dark: 0x2C374B)
    /// A small well inside a frosted card (a neutral icon tile, an empty tick, a quiet day).
    static let well = Color(light: 0x5A4220, 0.08, dark: 0xFFFFFF, 0.10)
    /// Opaque marks against frost and the calm page, or the reader and lock's teal cards.
    static let progressTrack = Color(light: 0x797167, dark: 0x8190A4)
    static let progressTrackOnTeal = Color(light: 0xC8D2CB, dark: 0x8DA7A3)
    /// Lighter saffron holds 3:1 even on the lock's more translucent day teal.
    static let saffronOnTeal = Color(light: 0xF2C36B, dark: 0xE2AD55)
    /// The selected tab on the glass tab bar: a deep amber that reads on light glass (saffron
    /// itself is too pale there), lamplight at night. Deepened from A86A12, which measured 2.5:1 on
    /// the selected pill over the peach afternoon (r44); 7A4705 is about 4.3:1 and still amber.
    static let tabTint = Color(light: 0x7A4705, dark: 0xF2C36B)
    /// Text drawn on saturated fills (always dark, in both themes).
    static let onAccent = Color(hex: 0x141414)
    /// Counts on a saffron-soft fill: ink by day, saffron at night (it glows on the dark amber).
    static let onSaffronSoft = Color(light: 0x141414, dark: 0xEDBC73)
    /// Deep teal for header cards (the reader's sura card).
    static let teal = Color(light: 0x2F5E58, dark: 0x27413E)

    // Legacy names used across views.
    static var dawn: Color { saffron }
    static var dawnSoft: Color { saffronSoft }
    static var sage: Color { palm }
    static var gold: Color { Color(light: 0xB7791F, dark: 0xDAB170) }

    /// Sheets that are always at night (Last Ten, the paywall): the night page.
    static let night = Color(hex: 0x0B111C)
    /// The plain page and its opaque cards, every screen without a painting (`PlainPage`): warm
    /// paper by day, the night's ink after Maghrib.
    static let plainPage = Color(hex: 0xF4EFE7)
    static let plainPageNight = Color(hex: 0x0E1420)
    static let plainCardNight = Color(hex: 0x1A2231)
    static let onNight = Color(hex: 0xFFF6E3)
    static let whatsapp = Color(hex: 0x1F9D57)

    /// Mushaf page colours (independent of the app theme so the reader can be paper or night).
    static let pagePaper = UIColor(hex: 0xFCF7EC)
    static let pageInk = UIColor(hex: 0x1F1A15)
    static let pageNight = UIColor(hex: 0x0B111C)
    static let pageNightInk = UIColor(hex: 0xEFE7D6)
    static let markerPaper = UIColor(hex: 0xA8772C)
    /// Small print beside the paper's gold (a page number between verses): the deep amber of the
    /// tab tint, 6.7:1 on the page where the gold is 3.4:1.
    static let markerPaperText = UIColor(hex: 0x7A4705)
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
        .custom(bold ? "BalooBhaijaan2-ExtraBold" : "BalooBhaijaan2-SemiBold", size: size, relativeTo: .title)
    }
    static func quran(_ size: CGFloat) -> Font { .custom("AmiriQuran-Regular", size: size, relativeTo: .body) }
    /// Amiri for du'a lines (classical naskh).
    static func naskh(_ size: CGFloat) -> Font { .custom("Amiri-Bold", size: size, relativeTo: .title) }
    // IBM Plex Sans Arabic for UI text.
    static func ui(_ size: CGFloat, _ weight: Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.fontName, size: size, relativeTo: style)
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
    static let title = ui(17, .bold, relativeTo: .headline)
    static let body = ui(15)
    static let bodyBold = ui(15, .bold)
    static let caption = ui(12.5, relativeTo: .caption)
    static let captionBold = ui(12.5, .bold, relativeTo: .caption)
    static let small = ui(11, .medium, relativeTo: .caption2)
    static let smallBold = ui(11, .bold, relativeTo: .caption2)

    /// Navigation bars use the same faces.
    static func applyUIKitAppearance() {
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
    static let doorClosed = "door-closed"
    static let doorOpen = "door-open"
    static let window = "window"
    static let family = "scene-family"
    static let rehal = "scene-rehal"
    /// The trail, moonlit (its path a little dim), and the same painting with the path in lamplight,
    /// shown along the path as far as the nights are kept (scripts/build_illustrations.py).
    static let lastTen = "scene-lastten"
    static let lastTenLit = "scene-lastten-lit"
    static let reminder = "scene-reminder"
    static let eid = "scene-eid"
    static let town = "scene-town"
    static let night = "scene-night"

    // Cut-outs on transparent backgrounds that sit on the page or overlap a card edge.
    static let cutDoor = "cut-door-ajar"
    static let cutRehal = "cut-rehal"
    static let cutTown = "cut-town"
    static let cutFamily = "cut-family"
    static let cutHouse = "cut-house"
    static let cutEid = "cut-eid"


    /// The big house on Home, one frame per prayer (see SkyMoment), plus the sky-only mask and the
    /// painted sun and moon laid over it.
    /// Home's house at one prayer's light; `open`: the same frame with its main (left) door open,
    /// once today's reading is done (only the doorway differs, so the two blend cleanly).
    static func house(_ frame: SkyFrame, open: Bool = false) -> String {
        "scene-house-\(frame.rawValue)" + (open ? "-open" : "")
    }
    static let houseSky = "scene-house-sky"
    static let sun = "sprite-sun"
    static let moon = "sprite-moon"

    /// The family tab's painting in one prayer's light: inside the same house, its majlis (gpt
    /// v28), front-on like Home's house. The roof is over us (the tamarisk beams whose ends poke out
    /// of Home's walls, palm-frond matting between them); in the back wall one window with open
    /// shutters shows the hour's sky, and by day its light falls on the floor. The family's
    /// cushions are round the mushaf on the rug, and at Isha the lantern beside it is the room's
    /// only light.
    static func majlis(_ frame: SkyFrame) -> String { "scene-majlis-\(frame.rawValue)" }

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
    case baba, mama, son, daughter, jadd, jaddah
    var id: String { rawValue }
    var asset: String { "avatar-\(rawValue)" }
    var label: String {
        switch self {
        case .baba: return "أب"
        case .mama: return "أم"
        case .son: return "ابن"
        case .daughter: return "ابنة"
        case .jadd: return "جَدّ"
        case .jaddah: return "جَدّة"
        }
    }
    static func forIndex(_ i: Int) -> AvatarKind { [.son, .mama, .baba, .daughter, .jadd, .jaddah][abs(i) % 6] }
}
