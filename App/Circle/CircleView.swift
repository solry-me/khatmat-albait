import SwiftUI
import WirdCore

/// Plaster colour of the generated house facade (sampled from house-roof.png) so the UI-built
/// facade continues the illustration seamlessly.
private let facade = Color(hex: 0xFCB358)

struct CircleView: View {
    @Environment(AppModel.self) private var model
    @Binding var pendingJoinCode: String?
    @State private var creating = false
    @State private var joining = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let circle = model.circles.primary {
                    CircleDetail(circle: circle)
                } else {
                    emptyState
                }
            }
            .scrollIndicators(.hidden)
            .background(Palette.paper.ignoresSafeArea())
            .sheet(isPresented: $creating) { CreateCircleSheet() }
            .sheet(isPresented: $joining) { JoinCircleSheet(code: pendingJoinCode ?? "") }
            .onChange(of: pendingJoinCode) { _, code in if code != nil { joining = true } }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Image(Art.family)
                .resizable().scaledToFill()
                .frame(height: 300).frame(maxWidth: .infinity).clipped()
                .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
                .background(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).fill(Palette.edge.opacity(0.85)).offset(y: 4))
                .overlay(alignment: .topLeading) { TapeLabel(text: "ختمة العائلة", angle: -5).padding(14) }
                .padding(.top, 12)

            Text(Copy.Circle.createTitle).font(Typo.display(30)).foregroundStyle(Palette.ink).padding(.top, 26)
            Text(Copy.Circle.createBody)
                .font(Typo.body).foregroundStyle(Palette.ink2)
                .multilineTextAlignment(.center).lineSpacing(4)
                .padding(.top, 8).padding(.horizontal, 12)
            Button(Copy.Circle.createButton) { creating = true }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 24)
            Button(Copy.Circle.joinButton) { joining = true }
                .buttonStyle(SecondaryButtonStyle())
                .padding(.top, 8)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 100)
    }
}

struct CircleDetail: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    @State private var inviteCard: Image?

    private func memberIndex(_ memberID: String?) -> Int? {
        circle.members.firstIndex { $0.id == memberID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(Copy.Circle.title).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                    Spacer()
                    Text(circle.code)
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .environment(\.layoutDirection, .leftToRight)
                        .textSelection(.enabled)
                }
                Text(circle.name).font(Typo.display(30)).foregroundStyle(Palette.ink)
                if let dedication = circle.dedication, !dedication.isEmpty {
                    Text(dedication).font(Typo.display(15, bold: false)).foregroundStyle(Palette.red)
                }
            }
            .padding(.top, 8)

            HouseView(circle: circle, myID: model.circles.myID) { juz in
                model.circles.toggleJuz(juz, in: circle.id)
            }
            .padding(.top, 14)

            SectionHeader(title: Copy.Circle.todayTitle, trailing: Copy.Home.circleSummary(circle.doneTodayCount, circle.members.count))
                .padding(.top, 22)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(circle.members.enumerated()), id: \.element.id) { i, m in
                        MemberChip(member: m, index: i, isMe: m.id == model.circles.myID)
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, Metrics.gutter)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Metrics.gutter)
            .padding(.top, 8)

            ShareLink(item: Copy.Circle.inviteMessage(code: circle.code, link: model.circles.inviteURL(for: circle).absoluteString)) {
                Label(Copy.Circle.invite, systemImage: "paperplane.fill")
            }
            .buttonStyle(PrimaryButtonStyle(fill: Palette.whatsapp, text: .white))
            .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
            .padding(.top, 18)

            if let card = inviteCard {
                ShareLink(item: card, preview: SharePreview(circle.name, image: card)) {
                    Label(Copy.Circle.shareCard, systemImage: "photo")
                }
                .buttonStyle(QuietButtonStyle())
                .frame(maxWidth: .infinity)
                .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared, ["kind": "card"]) })
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 100)
        .task(id: circle) { inviteCard = InviteCard.render(circle) }
    }
}

/// The family house: the generated rooftop at night, then a plaster facade with 30 windows,
/// one per juz. A window lights up when its juz is read; the strip under it shows whose juz it is.
struct HouseView: View {
    let circle: ReadingCircle
    let myID: String
    var compact = false
    var toggle: (Int) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            Image(Art.houseRoof)
                .resizable().scaledToFill()
                .frame(height: compact ? 120 : 150, alignment: .top)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(alignment: .topLeading) {
                    Text(Copy.Circle.juzDone(circle.juzDoneCount))
                        .font(Typo.smallBold).foregroundStyle(Palette.onNight)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.black.opacity(0.25), in: Capsule())
                        .padding(12)
                }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 10) {
                ForEach(circle.khatmah) { slot in
                    let idx = circle.members.firstIndex { $0.id == slot.memberID }
                    WindowTile(slot: slot, owner: idx.map(Palette.member), mine: slot.memberID == myID) {
                        if slot.memberID == myID { toggle(slot.juz) }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .padding(.bottom, 14)
            .background(facade)
        }
        .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
        .background(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).fill(Palette.edge.opacity(0.85)).offset(y: 4))
        .padding(.bottom, 4)
        .sensoryFeedback(.success, trigger: circle.juzDoneCount)
    }
}

struct WindowTile: View {
    let slot: JuzSlot
    let owner: Color?
    let mine: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            VStack(spacing: 3) {
                ZStack {
                    Image(Art.window)
                        .resizable().scaledToFit()
                        .saturation(slot.done ? 1 : 0.15)
                        .brightness(slot.done ? 0 : -0.42)
                        .shadow(color: slot.done ? Color(hex: 0xFFD27A).opacity(0.9) : .clear, radius: 8)
                    Text(slot.juz.ar)
                        .font(Typo.display(13))
                        .foregroundStyle(slot.done ? Palette.edge : Color(hex: 0xF3D9A8))
                        .offset(y: 4)
                }
                .frame(height: 44)
                .overlay {
                    if mine && !slot.done {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Palette.edge, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .padding(-3)
                    }
                }
                Capsule().fill(owner ?? .white.opacity(0.4)).frame(height: 4).padding(.horizontal, 6)
            }
        }
        .buttonStyle(.plain)
        .disabled(!mine)
        .accessibilityLabel(Copy.Reader.juz(slot.juz))
        .accessibilityValue(slot.done ? "مكتمل" : "")
    }
}

struct MemberChip: View {
    let member: CircleMember
    let index: Int
    let isMe: Bool

    var body: some View {
        HStack(spacing: 10) {
            Avatar(name: member.name, colorIndex: index, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 38, ring: nil)
            VStack(alignment: .leading, spacing: 4) {
                Text(isMe ? "\(member.name) (\(Copy.Circle.you))" : member.name)
                    .font(Typo.ui(13.5, .bold)).foregroundStyle(Palette.ink).lineLimit(1)
                if member.isDoneToday {
                    Badge(text: Copy.Common.done, fill: Palette.palmSoft, icon: "checkmark")
                } else {
                    HStack(spacing: 6) {
                        ChunkyProgress(value: member.progress).frame(width: 54).scaleEffect(y: 0.7)
                        Text(Copy.Home.progress(member.todayPages, member.todayTarget)).font(Typo.small).foregroundStyle(Palette.ink2)
                    }
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .modifier(MemberChipBackground(done: member.isDoneToday))
        .accessibilityElement(children: .combine)
    }
}

private struct MemberChipBackground: ViewModifier {
    let done: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if done {
            content.sticker(padding: 0, radius: 18)
        } else {
            content.dashed(padding: 0, radius: 18)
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
                Text(Copy.appName).font(Typo.display(16)).foregroundStyle(Palette.saffron)
                Text(circle.name).font(Typo.display(28)).foregroundStyle(Palette.ink)
                if let d = circle.dedication, !d.isEmpty {
                    Text(d).font(Typo.display(14, bold: false)).foregroundStyle(Palette.red)
                }
            }
            .padding(.vertical, 18)
            HouseView(circle: circle, myID: "", compact: true)
                .padding(.horizontal, 16)
            VStack(spacing: 4) {
                Text(Copy.Circle.cardFooter).font(Typo.caption).foregroundStyle(Palette.ink2)
                Text(circle.code).font(.system(size: 26, weight: .heavy, design: .monospaced)).tracking(4)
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

struct AvatarPicker: View {
    @Binding var selection: AvatarKind

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AvatarKind.allCases) { kind in
                Button { selection = kind } label: {
                    VStack(spacing: 4) {
                        Avatar(name: kind.label, colorIndex: 0, kind: kind, size: 44, ring: nil)
                            .overlay(Circle().stroke(selection == kind ? Palette.saffron : .clear, lineWidth: 3).padding(-3))
                        Text(kind.label).font(Typo.small).foregroundStyle(selection == kind ? Palette.ink : Palette.ink2)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

struct CreateCircleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var myName = ""
    @State private var dedication = ""
    @State private var avatar: AvatarKind = .son

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(Copy.Circle.createTitle).font(Typo.display(28)).foregroundStyle(Palette.ink)
                field(Copy.Circle.namePlaceholder, $name)
                field(Copy.Circle.yourName, $myName)
                Text("صورتك في الحلقة").font(Typo.captionBold).foregroundStyle(Palette.ink2)
                AvatarPicker(selection: $avatar)
                field(Copy.Circle.dedicationPlaceholder, $dedication)
                Button(Copy.Circle.createButton) {
                    let display = myName.isEmpty ? model.settings.displayName : myName
                    if !myName.isEmpty { model.settings.displayName = myName }
                    model.settings.avatar = avatar.rawValue
                    _ = model.circles.create(name: name.isEmpty ? Copy.Circle.title : name,
                                             myName: display.isEmpty ? Copy.Circle.you : display,
                                             avatar: avatar.rawValue,
                                             dedication: dedication.isEmpty ? nil : dedication)
                    model.circles.reportProgress(pages: model.pagesReadToday, target: model.targetToday, streak: model.streak)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
            }
            .padding(24)
        }
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .onAppear {
            myName = model.settings.displayName
            avatar = AvatarKind(rawValue: model.settings.avatar ?? "") ?? .son
        }
    }

    private func field(_ placeholder: String, _ text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(Typo.body)
            .padding(14)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
    }
}

struct JoinCircleSheet: View {
    @Environment(AppModel.self) private var model
    @State var code: String
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(Copy.Circle.joinButton).font(Typo.display(28)).foregroundStyle(Palette.ink)
            TextField("K7Q2MX", text: $code)
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .multilineTextAlignment(.center)
                .padding(14)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                .environment(\.layoutDirection, .leftToRight)
            if let message { Text(message).font(Typo.caption).foregroundStyle(Palette.ink2) }
            Spacer()
            Button(Copy.Common.next) {
                Task {
                    let ok = await model.circles.join(code: code, myName: model.settings.displayName)
                    if !ok { message = Copy.Circle.joinSoon }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(code.count < 4)
        }
        .padding(24)
        .background(Palette.paper.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium])
    }
}
