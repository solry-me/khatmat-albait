import SwiftUI
import WirdCore

/// The house for the shareable card: Home's house at night, and how much of the khatmah is read under it.
struct HouseView: View {
    let circle: ReadingCircle
    private static let width: CGFloat = 348

    var body: some View {
        let width = Self.width, shape = RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous)
        VStack(spacing: 12) {
            SkyPainting(moment: .still(.isha), size: CGSize(width: width, height: width * 0.62))
                .frame(width: width, height: width * 0.62)
                .clipShape(shape)
                .modifier(CardShadow())
            JuzBar(circle: circle)
                .frame(width: width)
        }
    }
}

/// A shareable picture of the circle (for WhatsApp chats and Status).
struct InviteCard: View {
    let circle: ReadingCircle

    @MainActor static func render(_ circle: ReadingCircle) -> Image? {
        let renderer = ImageRenderer(content: InviteCard(circle: circle).environment(\.layoutDirection, .rightToLeft))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                // Deep amber, not saffron: saffron on the card's cream is under 2:1.
                Text(Copy.appName).font(Typo.display(16)).foregroundStyle(Palette.amber)
                Text(circle.name).font(Typo.display(28)).foregroundStyle(Palette.ink)
                if let d = circle.dedication, !d.isEmpty {
                    // Ink 2 as on the family's khatmah card (red is for errors, and was under 4:1 here).
                    Text(d).font(Typo.display(14, bold: false)).foregroundStyle(Palette.ink2)
                }
            }
            .padding(.vertical, 18)
            HouseView(circle: circle)
                .padding(.horizontal, 16)
            VStack(spacing: 4) {
                Text(Copy.Circle.cardFooter).font(Typo.caption).foregroundStyle(Palette.ink2)
                Text(Copy.Circle.formattedCode(circle.code)).font(.system(size: 26, weight: .heavy, design: .monospaced)).tracking(4)
                    .foregroundStyle(Palette.ink)
                    .environment(\.layoutDirection, .leftToRight)
            }
            .padding(.vertical, 18)
        }
        .frame(width: 380)
        .background(Color(hex: 0xF3E9D7))
        .environment(\.colorScheme, .light)
    }
}
