import SwiftUI
import WirdCore

/// The family today: one face per member in a ring that fills with today's reading (saffron while
/// under way, a closed palm ring once done, no tick), «أنت» under your own, and inviting as the last face.
/// Every face, and «التفاصيل», opens who holds which juz.
struct FamilyToday: View {
    let circle: ReadingCircle
    let myID: String
    let inviteText: String?
    var openDetails: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(Copy.Circle.familyToday).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button(action: openDetails) {
                    HStack(spacing: 6) {
                        Text(Copy.Circle.details).font(Typo.captionBold)
                        Chevron()
                    }
                    .foregroundStyle(Palette.inkSoft)
                    .frame(minHeight: 44)       // Apple's minimum touch target
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let summary = Copy.Circle.todaySummary(circle) {
                Text(summary).font(Typo.small).foregroundStyle(Palette.inkSoft)
            }
            FacesRow(circle: circle, myID: myID, seats: 5, tap: openDetails) { invite }
                .padding(.top, 12)
        }
        .panel(padding: 16)
    }

    @ViewBuilder private var invite: some View {
        if let inviteText {
            ShareLink(item: inviteText) { InviteFace() }
                .buttonStyle(FlatPressStyle())
                .frame(maxWidth: .infinity)
                .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
        }
    }

}

/// The household's faces, always whole. A family bigger than the row shows you, the next few, and how
/// many others there are; «التفاصيل» names them all. (The row scrolled sideways, and whatever stood at
/// its edge was half a face without a name.) At accessibility sizes everyone is shown, in rows.
struct FacesRow<Last: View>: View {
    let circle: ReadingCircle
    let myID: String
    /// Faces the row has room for, beside `last` (the family tab's invite seat).
    let seats: Int
    /// Set when each face opens something itself; nil inside a card that is one button.
    var tap: (() -> Void)?
    @ViewBuilder var last: () -> Last
    @ScaledMetric(relativeTo: .body) private var column: CGFloat = 56
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let people = circle.members.filter { $0.id == myID } + circle.members.filter { $0.id != myID }
        if typeSize.isAccessibilitySize {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: column), spacing: 8, alignment: .top)],
                      alignment: .leading, spacing: 14) {
                ForEach(people) { face($0) }
                last()
            }
        } else {
            let shown = people.count <= seats ? people : Array(people.prefix(seats - 1))
            // No gaps of their own: they share the width evenly, and six seats still fit an SE.
            HStack(alignment: .top, spacing: 0) {
                ForEach(shown) { face($0).frame(maxWidth: .infinity) }
                if people.count > shown.count {
                    pressable(OthersFace(count: people.count - shown.count)).frame(maxWidth: .infinity)
                }
                last()
            }
        }
    }

    private func face(_ m: CircleMember) -> some View {
        pressable(FaceRing(member: m, label: m.id == myID ? Copy.Circle.you : m.name))
    }

    @ViewBuilder private func pressable(_ face: some View) -> some View {
        if let tap { Button(action: tap) { face }.buttonStyle(FlatPressStyle()) } else { face }
    }
}

/// The rest of a big household, as one seat: how many.
private struct OthersFace: View {
    let count: Int

    var body: some View {
        VStack(spacing: 8) {
            Text(count.ar)
                .font(Typo.display(17)).foregroundStyle(Palette.ink)
                .padding(.top, 3)       // Baloo sits high in its line box
                .frame(width: 42, height: 42)
                .background(Palette.well, in: Circle())
                .frame(width: 49, height: 53)
            FaceName(text: Copy.Circle.others(count), color: Palette.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Circle.othersSpoken(count))
    }
}

/// One member's face in today's ring.
struct FaceRing: View {
    let member: CircleMember
    let label: String

    var body: some View {
        VStack(spacing: 8) {
            // Missing reports and days without a goal share the same bare face. A dashed
            // track means a real goal, and only the palm ring closes.
            ZStack {
                if member.isDoneToday {
                    Circle().stroke(Palette.palmDeep, lineWidth: 3.5)
                } else if member.todayTarget > 0 {
                    Circle().stroke(Palette.progressTrack, style: StrokeStyle(lineWidth: 2, dash: [3, 4]))
                    if member.progress > 0 {
                        Circle().trim(from: 0, to: min(member.progress, 0.92))
                            .stroke(Palette.amber, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
                Avatar(name: member.name, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 40, ring: nil)
            }
            .frame(width: 49, height: 49)
            .padding(.vertical, 2)
            FaceName(text: label)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Copy.Circle.todayStatus(member))
    }
}

/// Inviting, as the row's last face: an empty dashed seat with a person-plus.
private struct InviteFace: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink2)
                .frame(width: 42, height: 42)
                .overlay(Circle().strokeBorder(Palette.controlEdge, style: StrokeStyle(lineWidth: 2, dash: [4, 4])))
                .frame(width: 49, height: 53)
            FaceName(text: Copy.Circle.inviteShort, color: Palette.ink2)
        }
        // One element with the full words: a label on the bare stack reached each child, so the
        // glyph and «دعوة» were read as two.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Circle.invite)
    }
}

/// The name under a face. On one line, long names («عبد الرحمن», «أم عبد الله») were cut off at
/// 56 pt. Now a name breaks at its space onto a second line, centred, so it is read whole; only a
/// single word too long for the column shrinks a little and then ends in an ellipsis.
private struct FaceName: View {
    @ScaledMetric(relativeTo: .body) private var columnWidth: CGFloat = 56
    let text: String
    var color: Color = Palette.ink

    var body: some View {
        Text(text).font(Typo.ui(12, .bold)).foregroundStyle(color)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .truncationMode(.tail)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: columnWidth)
    }
}
