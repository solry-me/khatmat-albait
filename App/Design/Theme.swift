import SwiftUI
import UIKit

// Design language «فجر» (dawn): warm paper, deep night ink, and the amber light of dawn.
// Calm and adult on purpose: no cartoon mascots, no flames, no green-and-gold clichés.
// The signature is the arch (a doorway that fills with light as you read, i.e. "your phone
// opens after your wird") under a sky that follows the real time of day.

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
    static let paper = Color(light: 0xF3EDE2, dark: 0x0E0F20)
    static let card = Color(light: 0xFBF8F1, dark: 0x17182E)
    static let raised = Color(light: 0xFFFFFF, dark: 0x1F2040)
    static let ink = Color(light: 0x1E1B2E, dark: 0xF2ECDF)
    static let ink2 = Color(light: 0x6E6879, dark: 0xA7A2B6)
    static let ink3 = Color(light: 0xA39DA9, dark: 0x6D6982)
    static let line = Color(light: 0xE4DBCB, dark: 0x2A2B48)
    static let dawn = Color(light: 0xCF7F40, dark: 0xF0A868)
    static let dawnSoft = Color(light: 0xF6E3CF, dark: 0x3A2C2A)
    static let gold = Color(light: 0xA8772C, dark: 0xD9AE62)
    static let sage = Color(light: 0x5F8A6B, dark: 0x7FB08C)
    static let night = Color(hex: 0x191B38)
    static let onNight = Color(hex: 0xFFF8EE)
    static let whatsapp = Color(hex: 0x1F8F5F)

    /// Mushaf page colours (independent of the app theme so the reader can be paper or night).
    static let pagePaper = UIColor(hex: 0xFBF6EA)
    static let pageInk = UIColor(hex: 0x1C1A17)
    static let pageNight = UIColor(hex: 0x121326)
    static let pageNightInk = UIColor(hex: 0xEDE6D6)
    static let markerPaper = UIColor(hex: 0xA8772C)
    static let markerNight = UIColor(hex: 0xD9AE62)

    /// Member colours in circles (warm, distinguishable, never pure green/gold).
    static let members: [Color] = ([0xC2724B, 0x5F8A6B, 0x4B5D99, 0xA0598A, 0xB08A3E, 0x3F8C99, 0x8A6BB8, 0xC25A5A] as [UInt32])
        .map { Color(hex: $0) }
    static func member(_ index: Int) -> Color { members[abs(index) % members.count] }
}

enum Typo {
    /// Amiri: headings and large numerals. Gives the app its book-like, calligraphic voice.
    static func display(_ size: CGFloat, bold: Bool = true) -> Font {
        .custom(bold ? "Amiri-Bold" : "Amiri-Regular", size: size, relativeTo: .title)
    }
    static func quran(_ size: CGFloat) -> Font { .custom("AmiriQuran-Regular", size: size, relativeTo: .body) }
    // UI text uses SF Arabic (system), which is crisp at small sizes and supports Dynamic Type.
    static let title = Font.system(size: 17, weight: .bold)
    static let body = Font.system(size: 15)
    static let bodyBold = Font.system(size: 15, weight: .semibold)
    static let caption = Font.system(size: 12.5)
    static let captionBold = Font.system(size: 12.5, weight: .semibold)
    static let small = Font.system(size: 11)
}

enum Metrics {
    static let gutter: CGFloat = 20
    static let cardRadius: CGFloat = 24
    static let heroRadius: CGFloat = 30
}
