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
            guard base.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a) else { return UIColor(hex: 0x0A0E13) }
            return UIColor(red: r * k, green: g * k, blue: b * k, alpha: 1)
        })
    }
}

/// Night palette trial (Hamza, 17 Dec 2026: "I don't like the color palette" of the dark theme).
/// a: the slate night of DARK.md; b: neutral glass; c: midnight blue; d: warm lamplit. Picked by a
/// screenshot's "+x" suffix; to be collapsed to the chosen one.
enum NightTrial {
    static let variant: Character = ScreenshotMode.nightTrial ?? "a"
    static func pick(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) -> UInt32 {
        switch variant { case "b": return b; case "c": return c; case "d": return d; default: return a }
    }
}

enum Palette {
    // «ختمة البيت» v3: clean cream pages, near-black ink and 2pt outlines with hard shadows,
    // muted earthy Najdi-door accents (mustard, brick, slate, sage).
    //
    // Night (v4, 11 Dec 2026, design/DARK.md): the same house after dark. The surfaces are its
    // moonlit plaster, a low-chroma slate blue taken from the Isha painting (never violet); the page
    // is the night sky behind it; the text is the cream of the daytime paper; the warm accents are
    // the lamplight in its vents, matte, not glaring. Depth comes from lighter faces, not lines:
    // display cards have a quiet outline and no step at night, and only pressable things stand on a
    // step (see `StickerCard`, PRESSABLE.md).
    static let paper = Color(light: 0xFBF4E6, dark: NightTrial.pick(0x141A22, 0x0D0D10, 0x0A1020, 0x15110E))
    /// A sheet over the app (the record, settings, the family forms): Apple's elevated background,
    /// a step lighter than the page at night.
    static let sheet = Color(light: 0xFBF4E6, dark: NightTrial.pick(0x1C2430, 0x18181C, 0x121A30, 0x1F1914))
    static let card = Color(light: 0xFFFCF5, dark: NightTrial.pick(0x293442, 0x1F1F24, 0x18223D, 0x2A221C))
    static let raised = Color(light: 0xFFFFFF, dark: NightTrial.pick(0x34404F, 0x2C2C32, 0x223051, 0x372C24))
    static let plaster = Color(light: 0xEDE2CC, dark: NightTrial.pick(0x303A48, 0x28282D, 0x1F2A47, 0x30271F))
    static let ink = Color(light: 0x141414, dark: 0xF3EADB)
    static let ink2 = Color(light: 0x5F5A54, dark: 0xC4BCB0)
    /// Faint (days still to come, hints): darker by day than on paper, since it sits on frosted glass
    /// over a coloured sky now (GLASS.md); still lighter than ink2.
    static let ink3 = Color(light: 0x857C71, dark: 0xA7A196)
    /// Secondary text that sits straight on the sky wash, not on a card. By day the wash deepens
    /// towards the foot, where grey `ink2` sank to 2.5:1; softened ink holds 4.5:1 down there.
    static let inkSoft = Color(light: 0x141414, 0.8, dark: 0xC4BCB0, 1)
    /// An example in an empty text box: readable (3.5:1 on a card), still lighter than typed text.
    static let placeholder = Color(light: 0x8A847B, dark: 0xA39D92)
    static let line = Color(light: 0xE6DCC9, dark: NightTrial.pick(0x3A4553, 0x323238, 0x2A3657, 0x3D3128))
    /// Outlines of cards, tiles and neutral buttons: ink by day, a quiet plaster line at night.
    static let edge = Color(light: 0x141414, dark: NightTrial.pick(0x4B5664, 0x45454D, 0x3A4870, 0x54453A))
    /// The outline of something you set or fill in, which must be seen even when empty: an empty
    /// tick ring, a switch that's off, a radio, a dashed day still to do. Ink by day; at night a
    /// light slate with at least 3:1 against the cards.
    static let controlEdge = Color(light: 0x141414, dark: NightTrial.pick(0x8693A0, 0x8E8E98, 0x8796C4, 0x9F8E7E))
    /// What a chosen option stands on: soft saffron by day; at night a plain raised face, since a
    /// broad dark amber reads brown. The saffron outline and tick say "chosen" in both.
    static let chosen = Color(light: 0xF6E0B0, dark: NightTrial.pick(0x34404F, 0x2C2C32, 0x223051, 0x372C24))
    /// Outlines are 2 pt by day (the ink sticker line); at night a card is set apart by its lighter
    /// face, so its outline is quieter.
    static func outline(_ scheme: ColorScheme) -> CGFloat { scheme == .dark ? 1.5 : 2 }
    /// The hard step under raised things: ink by day, a shadow darker than the page at night.
    static let lift = Color(light: 0x141414, dark: NightTrial.pick(0x0A0E13, 0x050506, 0x05080F, 0x0A0705))

    static let saffron = Color(light: 0xEDAA33, dark: 0xDCA54C)
    /// Soft fills carry `ink` (dark by day, cream at night), never `onAccent`.
    static let saffronSoft = Color(light: 0xF6E0B0, dark: 0x3A3226)
    static let red = Color(light: 0xCC6047, dark: 0xD9907C)
    /// Sadu brick for solid tiles (the settings tile on Home).
    static let brick = Color(light: 0xCC6047, dark: 0xC27A66)
    static let redSoft = Color(light: 0xF3D9CF, dark: 0x3F2C2A)
    static let blue = Color(light: 0x4F8396, dark: 0x93B4C3)
    static let blueSoft = Color(light: 0xDCE8EB, dark: 0x26333E)
    static let palm = Color(light: 0x5B9A72, dark: NightTrial.pick(0x8FB89A, 0x7CC79A, 0x7FCBA0, 0x9DC6A0))
    static let palmSoft = Color(light: 0xDDEBDD, dark: NightTrial.pick(0x25362C, 0x1C3326, 0x183530, 0x2A3527))
    /// Palm for small marks by day (a bar's fill, a ring, a list's check): day palm measured
    /// 2–2.8:1 against a track or a pale row, this holds 3.5:1 or more. Fills and buttons keep palm.
    static let palmDeep = Color(light: 0x2F6E4B, dark: NightTrial.pick(0x8FB89A, 0x7CC79A, 0x7FCBA0, 0x9DC6A0))
    static let lilac = Color(light: 0x8E7BB8, dark: 0xB3A3D0)
    /// Plus's colour as text (the word «بلس» in the paywall's headline): deep enough to read on paper.
    static let lilacInk = Color(light: 0x6F5A9E, dark: 0xB3A3D0)
    static let sky = Color(light: 0x9CC3D2, dark: 0x93B5C3)
    /// Glass (GLASS.md, after Revolut's look): the milk in a frosted card over the sky backdrop.
    static let frost = Color(light: 0xFFFCF5, 0.42, dark: NightTrial.pick(0x34465C, 0x2A2A30, 0x1E2C52, 0x4A3829), 0.5)
    /// The bright rim along a frosted card's top edge, fading down its sides.
    static let rimTop = Color(light: 0xFFFFFF, 0.9, dark: 0xFFFFFF, 0.22)
    static let rimBottom = Color(light: 0xFFFFFF, 0.25, dark: 0xFFFFFF, 0.05)
    /// A small well inside a frosted card (a neutral icon tile, an empty tick, a quiet day, a track).
    static let well = Color(light: 0x5A4220, 0.08, dark: 0xFFFFFF, 0.10)
    /// The selected tab on the glass tab bar: a deep amber that reads on light glass (saffron
    /// itself is too pale there), lamplight at night.
    static let tabTint = Color(light: 0xA86A12, dark: 0xF2C36B)
    /// The ring on what's happening now (the prayer of now, the current verse): saffron, deeper by
    /// day so it stands off a sunlit picture and the frost.
    static let nowRing = Color(light: 0xC27C14, dark: 0xEDAA33)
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
    static let night = Color(hex: NightTrial.pick(0x141A22, 0x0D0D10, 0x0A1020, 0x15110E))
    static let onNight = Color(hex: 0xFFF6E3)
    static let whatsapp = Color(hex: 0x1F9D57)

    /// Mushaf page colours (independent of the app theme so the reader can be paper or night).
    static let pagePaper = UIColor(hex: 0xFCF7EC)
    static let pageInk = UIColor(hex: 0x1F1A15)
    static let pageNight = UIColor(hex: 0x141A22)
    static let pageNightInk = UIColor(hex: 0xEFE7D6)
    static let markerPaper = UIColor(hex: 0xA8772C)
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

    /// The family tab's painting in one prayer's light, framed like Home's house: the same wall
    /// seen from inside its courtyard (gpt v25: Home's own frames mirrored), so the same two towers
    /// with their doors, closed and bolted. The vents show the sky by day and are dark at night;
    /// the family's cushions are round the mushaf between the doorways, and at Isha a small lantern
    /// beside it is the only warm light (nothing behind the wall can be lit).
    static func courtyard(_ frame: SkyFrame) -> String { "scene-courtyard-\(frame.rawValue)" }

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
        case .jadd: return "جد"
        case .jaddah: return "جدة"
        }
    }
    static func forIndex(_ i: Int) -> AvatarKind { [.son, .mama, .baba, .daughter, .jadd, .jaddah][abs(i) % 6] }
}
