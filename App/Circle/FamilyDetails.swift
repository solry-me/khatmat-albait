import SwiftUI
import WirdCore

/// The details behind the family row: everyone with the parts they hold and how many are read,
/// rounds completed before, and the invitation (button, code, card).
struct FamilyDetailsSheet: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    var review: (JuzSlot) -> Void
    @State private var inviteCard: Image?
    @State private var copied = false

    var body: some View {
        let live = model.circles.house(circle.id) ?? circle
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Circle.familyTitle,
                             subtitle: live.khatmahsCompleted > 0 ? Copy.Circle.completedBefore(live.khatmahsCompleted) : nil)
                // A part no one holds, above the names, so it isn't missed (r36 #5).
                if !live.freeParts.isEmpty { FreePartsCard(parts: live.freeParts, review: review) }
                MembersCard(circle: live, myID: model.circles.myID, review: review)
                if !live.code.isEmpty { invite(live) }
                // What the family sees of you: said here and where a house is made or joined, not
                // under the majlis every day.
                Text(Copy.Circle.privacy)
                    .font(Typo.small).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .environment(\.layoutDirection, .rightToLeft)
        .task(id: live) { inviteCard = live.code.isEmpty ? nil : InviteCard.render(live) }
    }

    /// One flat invite button, the code under it (a tap copies it), and the picture card quietly.
    private func invite(_ circle: ReadingCircle) -> some View {
        VStack(spacing: 8) {
            ShareLink(item: Copy.Circle.inviteMessage(code: circle.code, link: model.circles.inviteURL(for: circle).absoluteString)) {
                Label(Copy.Circle.invite, systemImage: "person.badge.plus")
            }
            .buttonStyle(SecondaryButtonStyle())
            .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    codeChip(circle).fixedSize()
                    cardLink(circle).fixedSize()
                }
                VStack(spacing: 4) {
                    codeChip(circle)
                    cardLink(circle)
                }
            }
        }
        .speaks(copied ? Copy.Circle.codeCopied : nil)
    }

    private func cardLink(_ circle: ReadingCircle) -> some View {
        let label = Label(Copy.Circle.shareCard, systemImage: "photo")
            .frame(minHeight: 44)       // as tall as the code beside it
            .contentShape(Rectangle())
        return Group {
            if let card = inviteCard {
                ShareLink(item: card, preview: SharePreview(circle.name, image: card)) { label }
                    .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared, ["kind": "card"]) })
            } else {
                // Its place is kept, so the code beside it doesn't slide when the picture is ready.
                label.accessibilityHidden(true)
            }
        }
        .font(Typo.captionBold).foregroundStyle(Palette.ink)
    }

    /// The invite code, quiet; a tap copies it.
    private func codeChip(_ circle: ReadingCircle) -> some View {
        Button {
            UIPasteboard.general.string = circle.code
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc").font(.system(size: 11, weight: .bold))
                    .frame(minWidth: 16)
                // One in the other's place: the shorter words drew the link beside them in, and let it out again.
                ZStack {
                    Text(Copy.Circle.formattedCode(circle.code)).font(.system(.footnote, design: .monospaced, weight: .heavy)).tracking(2)
                        .opacity(copied ? 0 : 1)
                    Text(Copy.Circle.codeCopied).font(Typo.smallBold).opacity(copied ? 1 : 0)
                }
            }
            // Softened ink, not grey ink2 (2.9:1 on the sheet's deep foot), and a full-height target.
            .foregroundStyle(Palette.inkSoft)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.success, trigger: copied) { _, new in new }
        .accessibilityLabel(Copy.Circle.codeLabel)
        // Letter by letter: read as a word it can't be passed on.
        .accessibilityValue(Text(verbatim: circle.code).speechSpellsOutCharacters())
        .accessibilityHint(Copy.Circle.copyHint)
    }
}

/// The family as a list (the details sheet): each one's picture, name, parts (with a small bar of
/// how many are read) and today's reading. Only your own parts open for review.
struct MembersCard: View {
    let circle: ReadingCircle
    let myID: String
    var review: (JuzSlot) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(circle.members.enumerated()), id: \.element.id) { i, m in
                if i > 0 { DashedDivider() }
                let parts = circle.khatmah.filter { $0.memberID == m.id }.sorted { $0.juz < $1.juz }
                MemberRow(member: m, isMe: m.id == myID, parts: parts)
                if m.id == myID && !parts.isEmpty {
                    DisclosureGroup {
                        ForEach(parts) { slot in
                            DashedDivider()
                            Button { review(slot) } label: {
                                ListRow(title: Copy.Reader.juz(slot.juz)) {
                                    EmptyView()
                                } trailing: {
                                    if slot.done { ListCheck(kind: .done) }
                                    Chevron()
                                }
                                .frame(minHeight: 44)
                            }
                            .buttonStyle(FlatPressStyle())
                            .accessibilityValue(slot.done ? Copy.Circle.legendRead : "")
                        }
                        // Once whoever stands under them has made room.
                        .transition(.inTurn)
                    } label: {
                        Text(Copy.Circle.reviewParts).font(Typo.captionBold)
                            .foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .tint(Palette.ink)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 4)
        .panel(padding: 0)
    }
}

/// The unfinished parts no one holds, as the same rows as your own parts; a tap opens the part,
/// where it can be taken.
struct FreePartsCard: View {
    let parts: [JuzSlot]
    var review: (JuzSlot) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.Circle.freeParts).font(Typo.display(17)).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.vertical, 12)
            ForEach(parts) { slot in
                DashedDivider()
                Button { review(slot) } label: {
                    ListRow(title: Copy.Reader.juz(slot.juz)) {
                        EmptyView()
                    } trailing: {
                        Chevron()
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(FlatPressStyle())
                .accessibilityValue(Copy.Circle.legendFree)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 4)
        .panel(padding: 0)
    }
}

struct MemberRow: View {
    let member: CircleMember
    let isMe: Bool
    let parts: [JuzSlot]

    var body: some View {
        let read = parts.filter(\.done).map(\.juz)
        HStack(spacing: 12) {
            Avatar(member, size: 42)
            let assignment = VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(member.name).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    if isMe { Text(verbatim: "(\(Copy.Circle.you))").font(Typo.caption).foregroundStyle(Palette.ink2) }
                }
                Text(Copy.Circle.memberParts(parts.map(\.juz))).font(Typo.caption).foregroundStyle(Palette.ink2)
                if !parts.isEmpty {
                    HStack(spacing: 2) {
                        // Each part's own state: the first N lit whenever N were done (r31).
                        ForEach(parts) { slot in
                            Capsule().fill(slot.done ? Palette.palmDeep : Palette.progressTrack)
                                .frame(height: slot.done ? 5 : 3)
                        }
                    }
                    .frame(width: CGFloat(min(parts.count, 10)) * 14)
                    .padding(.top, 2)
                }
            }
            let status = HStack(spacing: 6) {
                Text(Copy.Circle.todayStatus(member)).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                if member.isDoneToday { ListCheck(kind: .done, size: 14) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    assignment.fixedSize()
                    Spacer(minLength: 0)
                    status.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    assignment
                    status
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Copy.Circle.readParts(read, total: parts.count))
    }
}
