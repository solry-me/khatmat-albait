import SwiftUI
import WirdCore

/// A person's face: the painted one they chose. Until they choose, the first letter of their name, and
/// with no name either, iOS's plain figure. The app never picks a face for someone: it can't know if
/// they are a man, a woman or a child (owner, 23 Dec 2026).
struct Avatar: View {
    let name: String
    var kind: AvatarKind? = nil
    var size: CGFloat = 34
    var ring: Color? = Palette.card

    var body: some View {
        Group {
            if let kind {
                Image(kind.asset).resizable().scaledToFill()
            } else if let letter = name.first {
                // Sized by its disc, not by the text size.
                Text(String(letter)).font(.custom("BalooBhaijaan2-ExtraBold", fixedSize: size * 0.46))
                    .foregroundStyle(Palette.ink)
                    .padding(.top, size * 0.06)       // Baloo sits high in its line box
                    .frame(width: size, height: size)
                    .background(Palette.well)
            } else {
                Image(systemName: "person.fill").font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: size, height: size)
                    .background(Palette.well)
            }
        }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .padding(ring == nil ? 0 : 2.5)
            .background { if let ring { Circle().fill(ring) } }
            // Every face appears beside its name (or inside an element that says it), so VoiceOver
            // skips the picture rather than read the name twice.
            .accessibilityHidden(true)
    }
}

extension Avatar {
    /// A relative's face, as they chose it.
    init(_ member: CircleMember, size: CGFloat) {
        self.init(name: member.name, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: size, ring: nil)
    }
}
