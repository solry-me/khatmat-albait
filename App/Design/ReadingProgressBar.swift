import SwiftUI

/// A slim remaining track and a thicker fill, separated so the endpoint is visible
/// even when the two colours have similar luminance. Leading is the right in Arabic.
struct ReadingProgressBar: View {
    let fraction: Double
    let fill: Color
    var track: Color = Palette.progressTrack
    let height: CGFloat

    var body: some View {
        GeometryReader { g in
            let width = g.size.width
            let filled = fraction > 0 ? min(width, max(height, width * CGFloat(fraction))) : 0
            let gap = filled > 0 ? min(3, width - filled) : 0
            HStack(spacing: gap) {
                Capsule().fill(fill).frame(width: filled, height: height)
                Capsule().fill(track).frame(height: height / 2)
            }
        }
        .frame(height: height)
    }
}
