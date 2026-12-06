import SwiftUI
import UIKit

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
}

enum Palette {
    static let paper = Color(light: 0xF3E9D7, dark: 0x14172A)
    static let card = Color(light: 0xFBF6EC, dark: 0x1E2238)
    static let raised = Color(light: 0xFFFDF8, dark: 0x262B45)
    static let plaster = Color(light: 0xE8D5B2, dark: 0x2A2C44)
    static let ink = Color(light: 0x2B211A, dark: 0xF3EADB)
    static let ink2 = Color(light: 0x7A6A5C, dark: 0xB3A79A)
    static let ink3 = Color(light: 0xB3A391, dark: 0x6F6A80)
    static let line = Color(light: 0xE3D3B8, dark: 0x2E3350)
    /// Hard edge under raised buttons and sticker cards.
    static let edge = Color(light: 0x2B211A, dark: 0x05060E)

    static let saffron = Color(light: 0xE2A23B, dark: 0xF0B44E)
    static let saffronSoft = Color(light: 0xF8E6C2, dark: 0x3B3220)
    static let red = Color(light: 0xA8392B, dark: 0xD8695A)
    static let redSoft = Color(light: 0xF5DDD5, dark: 0x3C2427)
    static let blue = Color(light: 0x26557A, dark: 0x79A6CC)
    static let palm = Color(light: 0x5F7A4E, dark: 0x93B47E)
    static let palmSoft = Color(light: 0xE3EAD7, dark: 0x24301F)

    // Legacy names used across views.
    static var dawn: Color { saffron }
    static var dawnSoft: Color { saffronSoft }
    static var sage: Color { palm }
    static var gold: Color { Color(light: 0xA8772C, dark: 0xD9AE62) }

    static let night = Color(hex: 0x1C2340)
    static let onNight = Color(hex: 0xFBF3E4)
    static let whatsapp = Color(hex: 0x1F7A4F)

    /// Mushaf page colours (independent of the app theme so the reader can be paper or night).
    static let pagePaper = UIColor(hex: 0xFCF7EC)
    static let pageInk = UIColor(hex: 0x1F1A15)
    static let pageNight = UIColor(hex: 0x14172A)
    static let pageNightInk = UIColor(hex: 0xEFE7D6)
    static let markerPaper = UIColor(hex: 0xA8772C)
    static let markerNight = UIColor(hex: 0xD9AE62)

    /// Member colours in circles (the painted-door palette).
    static let members: [Color] = ([0xC9853F, 0x26557A, 0xA8392B, 0x5F7A4E, 0x8A6BB8, 0xD98C7B, 0x3F8C99, 0x6E4428] as [UInt32])
        .map { Color(hex: $0) }
    static func member(_ index: Int) -> Color { members[abs(index) % members.count] }
}

enum Typo {
    /// Alexandria: bold, contemporary Arabic display face for headlines and numbers.
    static func display(_ size: CGFloat, bold: Bool = true) -> Font {
        .custom(bold ? "Alexandria-ExtraBold" : "Alexandria-SemiBold", size: size, relativeTo: .title)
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
    static let title = ui(17, .bold, relativeTo: .headline)
    static let body = ui(15)
    static let bodyBold = ui(15, .bold)
    static let caption = ui(12.5, relativeTo: .caption)
    static let captionBold = ui(12.5, .bold, relativeTo: .caption)
    static let small = ui(11, .medium, relativeTo: .caption2)
    static let smallBold = ui(11, .bold, relativeTo: .caption2)

    /// Navigation bars and tab bars use the same faces.
    static func applyUIKitAppearance() {
        let title = UIFont(name: "Alexandria-ExtraBold", size: 17) ?? .boldSystemFont(ofSize: 17)
        let large = UIFont(name: "Alexandria-ExtraBold", size: 32) ?? .boldSystemFont(ofSize: 32)
        let nav = UINavigationBar.appearance()
        nav.titleTextAttributes = [.font: title]
        nav.largeTitleTextAttributes = [.font: large]
        let tab = UIFont(name: "IBMPlexSansArabic-Bold", size: 10.5) ?? .boldSystemFont(ofSize: 10.5)
        UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.font: tab], for: .selected)
    }
}

enum Metrics {
    static let gutter: CGFloat = 18
    static let cardRadius: CGFloat = 22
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
    static let lastTen = "scene-lastten"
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

    static func sky(_ slot: String) -> String { "sky-\(slot)" }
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
