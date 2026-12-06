import SwiftUI

/// The pointed arch: the app's signature shape (icon, home hero, paywall, completion).
struct ArchShape: Shape {
    /// Where the curved part starts, as a fraction of the height from the top.
    var springline: CGFloat = 0.45

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let s = h * springline
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + s))
        p.addCurve(to: CGPoint(x: rect.midX, y: rect.minY),
                   control1: CGPoint(x: rect.minX, y: rect.minY + s * 0.48),
                   control2: CGPoint(x: rect.minX + w * 0.25, y: rect.minY + s * 0.16))
        p.addCurve(to: CGPoint(x: rect.maxX, y: rect.minY + s),
                   control1: CGPoint(x: rect.maxX - w * 0.25, y: rect.minY + s * 0.16),
                   control2: CGPoint(x: rect.maxX, y: rect.minY + s * 0.48))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// The arch filling with light from the bottom as today's pages are read.
struct ArchProgress: View {
    var progress: Double
    var done: Bool
    var lineColor: Color = Palette.onNight

    @State private var glow = false

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                ArchShape()
                    .fill(Color.white.opacity(0.06))
                ZStack(alignment: .bottom) {
                    Color.clear
                    LinearGradient(colors: [Color(hex: 0xFFE2B8, alpha: done ? 0.75 : 0.42),
                                            Color(hex: 0xFFD39A, alpha: done ? 0.35 : 0.12)],
                                   startPoint: .bottom, endPoint: .top)
                        .frame(height: max(0, h * min(1, progress)))
                        .overlay(alignment: .top) {
                            if !done && progress > 0 {
                                Rectangle().fill(Color(hex: 0xFFE2B8)).frame(height: 1.5)
                            }
                        }
                }
                .clipShape(ArchShape())
                ArchShape()
                    .stroke(lineColor.opacity(done ? 0.9 : 0.55), lineWidth: done ? 2 : 1.5)
                if done {
                    ArchShape()
                        .stroke(Color(hex: 0xFFE2B8).opacity(glow ? 0.55 : 0.15), lineWidth: 10)
                        .blur(radius: 10)
                        .onAppear {
                            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { glow = true }
                        }
                }
            }
            .animation(.spring(response: 0.7, dampingFraction: 0.85), value: progress)
        }
        .accessibilityHidden(true)
    }
}

/// Eight-pointed star (khatam), used as the streak mark and small ornaments.
struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let inner = r * 0.72
        var p = Path()
        for i in 0..<16 {
            let angle = Double(i) * .pi / 8 - .pi / 2
            let radius = i.isMultiple(of: 2) ? r : inner
            let pt = CGPoint(x: c.x + CGFloat(cos(angle)) * radius, y: c.y + CGFloat(sin(angle)) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}
