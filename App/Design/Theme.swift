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

    /// The outline and hard edge of a raised control filled with this colour: ink by day; at night
    /// a deeper shade of the colour itself (a slate line around a saffron button looks pasted on).
    var edgeShade: Color {
        let base = UIColor(self)
        return Color(UIColor { traits in
            guard traits.userInterfaceStyle == .dark else { return UIColor(hex: 0x141414) }
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            guard base.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a) else { return UIColor(hex: 0x07080F) }
            return UIColor(red: r * 0.6, green: g * 0.6, blue: b * 0.6, alpha: 1)
        })
    }
}

enum Palette {
    // «ختمة البيت» v3: clean cream pages, near-black ink and 2pt outlines with hard shadows,
    // muted earthy Najdi-door accents (mustard, brick, slate, sage). Dark is a real night theme (also
    // used by the Today screen after Maghrib, when it follows the time of day). At night black lines
    // vanish on the navy page, so the sticker look is rebuilt the way light falls at night: cards are
    // a lighter navy with a quiet slate outline, they stand on a real shadow (darker than the page),
    // and coloured controls are outlined and lifted in a deeper shade of their own colour
    // (`edgeShade`), never in a grey line.
    static let paper = Color(light: 0xFBF4E6, dark: 0x131524)
    static let card = Color(light: 0xFFFCF5, dark: 0x222644)
    static let raised = Color(light: 0xFFFFFF, dark: 0x2B2F52)
    static let plaster = Color(light: 0xEDE2CC, dark: 0x2E3356)
    static let ink = Color(light: 0x141414, dark: 0xF6F0E4)
    static let ink2 = Color(light: 0x5F5A54, dark: 0xB9B5CB)
    static let ink3 = Color(light: 0xA39C93, dark: 0x7C7996)
    static let line = Color(light: 0xE6DCC9, dark: 0x343858)
    /// Outlines of cards, tiles and neutral buttons.
    static let edge = Color(light: 0x141414, dark: 0x3A4170)
    /// The hard edge under raised things: ink by day, a shadow darker than the page at night.
    static let lift = Color(light: 0x141414, dark: 0x07080F)

    static let saffron = Color(light: 0xEDAA33, dark: 0xF0B446)
    /// Soft fills carry `ink` (dark by day, cream at night), never `onAccent`.
    static let saffronSoft = Color(light: 0xF6E0B0, dark: 0x40361F)
    static let red = Color(light: 0xCC6047, dark: 0xE08470)
    /// Sadu brick for solid tiles (the same in both themes: the lighter night red is for text).
    static let brick = Color(hex: 0xCC6047)
    static let redSoft = Color(light: 0xF3D9CF, dark: 0x4E2A24)
    static let blue = Color(light: 0x4F8396, dark: 0x86B3C2)
    static let blueSoft = Color(light: 0xDCE8EB, dark: 0x203A47)
    static let palm = Color(light: 0x5B9A72, dark: 0x7DBB92)
    static let palmSoft = Color(light: 0xDDEBDD, dark: 0x26412F)
    static let lilac = Color(light: 0x8E7BB8, dark: 0xA897CC)
    static let sky = Color(light: 0x9CC3D2, dark: 0x9CC3D2)
    /// Text drawn on saturated fills (always dark, in both themes).
    static let onAccent = Color(hex: 0x141414)
    /// Counts on a saffron-soft fill: ink by day, saffron at night (it glows on the dark amber).
    static let onSaffronSoft = Color(light: 0x141414, dark: 0xF3C25E)
    /// Deep teal for header cards (the reader's sura card).
    static let teal = Color(light: 0x2F5E58, dark: 0x2B524D)

    // Legacy names used across views.
    static var dawn: Color { saffron }
    static var dawnSoft: Color { saffronSoft }
    static var sage: Color { palm }
    static var gold: Color { Color(light: 0xB7791F, dark: 0xF0B84E) }

    static let night = Color(hex: 0x141625)
    static let onNight = Color(hex: 0xFFF6E3)
    static let whatsapp = Color(hex: 0x1F9D57)

    /// Mushaf page colours (independent of the app theme so the reader can be paper or night).
    static let pagePaper = UIColor(hex: 0xFCF7EC)
    static let pageInk = UIColor(hex: 0x1F1A15)
    static let pageNight = UIColor(hex: 0x14172A)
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

    /// Navigation bars and tab bars use the same faces.
    static func applyUIKitAppearance() {
        let title = UIFont(name: "BalooBhaijaan2-ExtraBold", size: 17) ?? .boldSystemFont(ofSize: 17)
        let large = UIFont(name: "BalooBhaijaan2-ExtraBold", size: 32) ?? .boldSystemFont(ofSize: 32)
        let nav = UINavigationBar.appearance()
        nav.titleTextAttributes = [.font: title]
        nav.largeTitleTextAttributes = [.font: large]
        let tab = UIFont(name: "IBMPlexSansArabic-Bold", size: 10.5) ?? .boldSystemFont(ofSize: 10.5)
        UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .selected)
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
    static let houseRoof = "house-roof"
    static let window = "window"
    static let family = "scene-family"
    static let rehal = "scene-rehal"
    /// The roof on the last ten nights: every lantern lit, and every lantern dark (one picture).
    static let lastTenLit = "scene-lastten-lit"
    static let lastTenDark = "scene-lastten-dark"
    static let reminder = "scene-reminder"
    static let eid = "scene-eid"
    static let town = "scene-town"
    static let night = "scene-night"

    // v2: composed with the layout (see design/illustrations/gpt-brief-v2.md).
    /// Full-bleed home scene; the asset holds a day version and a night (dark mode) version.
    static let heroClosed = "hero-closed"
    static let heroOpen = "hero-open"
    static let windowDark = "window-dark"
    static let windowLit = "window-lit"
    static let wallPlaster = "wall-plaster"
    // Cut-outs on transparent backgrounds that sit on the page or overlap a card edge.
    static let cutDoor = "cut-door-ajar"
    static let cutRehal = "cut-rehal"
    static let cutLantern = "cut-lantern-hanging"
    static let cutTown = "cut-town"
    static let cutFamily = "cut-family"
    static let cutHouse = "cut-house"
    static let cutEid = "cut-eid"

    /// Cut-outs that hang from above (a chain runs off the top) rather than stand on the page.
    static func hangs(_ name: String) -> Bool { name == cutLantern }

    /// The big house on Home, one frame per prayer (see SkyMoment), plus the sky-only mask and the
    /// painted sun and moon laid over it.
    static func house(_ frame: SkyFrame) -> String { "scene-house-\(frame.rawValue)" }
    static let houseSky = "scene-house-sky"
    static let sun = "sprite-sun"
    static let moon = "sprite-moon"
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
