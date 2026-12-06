import SwiftUI
import WirdCore

/// Plaster colour of the generated house facade (sampled from house-roof.png) so the UI-built
/// facade continues the illustration seamlessly.
private let facade = Color(hex: 0xE5B06A)

struct CircleView: View {
    @Environment(AppModel.self) private var model
    @Binding var pendingJoinCode: String?
    var openReaderAt: (Int) -> Void = { _ in }
    @State private var creating = false
    @State private var joining = false

    var body: some View {
        NavigationStack {
            Group {
                if let circle = model.circles.primary {
                    CircleDetail(circle: circle, openReaderAt: openReaderAt)
                } else {
                    ScrollView { emptyState }.scrollIndicators(.hidden)
                }
            }
            .background(Palette.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $creating) { CreateCircleSheet().paperSheet() }
            .sheet(isPresented: $joining) { JoinCircleSheet(code: pendingJoinCode ?? "").paperSheet() }
            .onChange(of: pendingJoinCode) { _, code in if code != nil { joining = true } }
            .onAppear {
                // Straight from onboarding: build the house, or join one with a code.
                guard let intent = model.settings.pendingIntent else { return }
                model.settings.pendingIntent = nil
                if intent == "join" { joining = true } else if model.circles.primary == nil { creating = true }
            }
            // While the house is on screen, keep it in step with the family.
            .task {
                while !Task.isCancelled {
                    await model.circles.refresh()
                    try? await Task.sleep(for: .seconds(20))
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            // The family sits right on the page, no frame.
            Image(Art.cutFamily)
                .resizable().scaledToFit()
                .frame(maxWidth: 300)
                .padding(.top, 36)
                .overlay(alignment: .topLeading) { TapeLabel(text: "ختمة العائلة", angle: -5).offset(y: 30) }
                .accessibilityHidden(true)
            Text(Copy.Circle.createTitle).font(Typo.display(30)).foregroundStyle(Palette.ink).padding(.top, 22)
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
            Text(Copy.Circle.privacy)
                .font(Typo.small).foregroundStyle(Palette.ink2)
                .multilineTextAlignment(.center)
                .padding(.top, 14).padding(.horizontal, 20)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 24)
    }
}

struct CircleDetail: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    var openReaderAt: (Int) -> Void
    @State private var inviteCard: Image?
    @State private var selected: JuzSlot?

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // The house is the screen: roof and night sky behind the status bar, the family's
                    // name in the sky, one painted window per juz on the plaster wall.
                    HouseScene(circle: circle, myID: model.circles.myID, safeTop: geo.safeAreaInsets.top) { selected = $0 }

                    NextJuzCard(circle: circle, openReaderAt: openReaderAt) { selected = $0 }
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.top, -38)

                    HouseLegend()
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.top, 14)

                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader(title: Copy.Circle.todayTitle, trailing: Copy.Home.circleSummary(circle.doneTodayCount, circle.members.count))
                            .padding(.top, 24)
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
                        Text(Copy.Circle.privacy)
                            .font(Typo.small).foregroundStyle(Palette.ink3)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 24)
                }
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
        }
        .task(id: circle) { inviteCard = InviteCard.render(circle) }
        .sheet(item: $selected) { slot in
            JuzSheet(circle: circle, juz: slot.juz) { page in
                selected = nil
                openReaderAt(page)
            }
            .presentationDetents([.height(330)])
            .paperSheet()
        }
        .onAppear { if ScreenshotMode.screen == "juz" { selected = circle.khatmah.first { $0.memberID == model.circles.myID && !$0.done } } }
    }
}

/// Full-bleed family house: the painted rooftop at night (with the family's name in its sky), then
/// a plaster wall with 30 painted windows, one per juz. A window opens and glows when its juz is read.
struct HouseScene: View {
    let circle: ReadingCircle
    let myID: String
    let safeTop: CGFloat
    var select: (JuzSlot) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                GeometryReader { g in
                    let pull = max(0, g.frame(in: .scrollView).minY)
                    Image(Art.houseRoof)
                        .resizable().scaledToFill()
                        // Mirrored so the palm stands on the left, clear of the right-aligned title.
                        .scaleEffect(x: -1)
                        .frame(width: g.size.width, height: g.size.height + pull, alignment: .top)
                        .clipped()
                        .offset(y: -pull)
                }
                .accessibilityHidden(true)
                header
                    .padding(.top, safeTop + 6)
                    .padding(.horizontal, Metrics.gutter)
            }
            // Sky for the header, then the parapet and a band of plaster above the windows.
            .frame(height: 252 + safeTop)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 2) {
                ForEach(circle.khatmah) { slot in
                    let idx = circle.members.firstIndex { $0.id == slot.memberID }
                    WindowTile(slot: slot, owner: idx.map { circle.members[$0] }, ownerIndex: idx ?? 0,
                               mine: slot.memberID == myID, height: 44) { select(slot) }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 2)
            .padding(.bottom, 58)
            .background {
                PlasterWall()
            }
            // The wall's foot fades into the page.
            LinearGradient(colors: [facade, Palette.paper], startPoint: .top, endPoint: .bottom)
                .frame(height: 26)
        }
        .sensoryFeedback(.success, trigger: circle.juzDoneCount)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Copy.Circle.title).font(Typo.captionBold).foregroundStyle(Palette.onNight.opacity(0.75))
                Text(circle.name).font(Typo.display(30)).foregroundStyle(Palette.onNight)
                if let dedication = circle.dedication, !dedication.isEmpty {
                    Text(dedication).font(Typo.display(15, bold: false)).foregroundStyle(Color(hex: 0xF0B47A))
                }
                Text(Copy.Circle.juzDone(circle.juzDoneCount))
                    .font(Typo.smallBold).foregroundStyle(Palette.onNight)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.black.opacity(0.28), in: Capsule())
                    .padding(.top, 6)
            }
            Spacer()
            Text(circle.code)
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(Palette.onNight)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Palette.onNight.opacity(0.5), lineWidth: 1))
                .environment(\.layoutDirection, .leftToRight)
                .textSelection(.enabled)
                .accessibilityLabel("\(Copy.Circle.codeLabel) \(circle.code)")
                .padding(.top, 4)
        }
    }
}

/// Framed house for the shareable card (rendered off-screen).
struct HouseView: View {
    let circle: ReadingCircle
    let myID: String
    var compact = false
    var toggle: (Int) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            Image(Art.houseRoof)
                .resizable().scaledToFill()
                .scaleEffect(x: -1)
                .frame(height: compact ? 150 : 236, alignment: .bottom)
                .frame(maxWidth: .infinity)
                .clipped()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 8) {
                ForEach(circle.khatmah) { slot in
                    let idx = circle.members.firstIndex { $0.id == slot.memberID }
                    WindowTile(slot: slot, owner: idx.map { circle.members[$0] }, ownerIndex: idx ?? 0, mine: false) {}
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 14)
            .background {
                PlasterWall()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
    }
}

/// One painted window per juz: shutters closed until it's read, then open and lit. The owner's
/// avatar sits on the sill; my unread windows get a saffron ring so I can find them.
struct WindowTile: View {
    let slot: JuzSlot
    let owner: CircleMember?
    let ownerIndex: Int
    let mine: Bool
    var height: CGFloat = 50
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            ZStack(alignment: .bottom) {
                Image(slot.done ? Art.windowLit : Art.windowDark)
                    .resizable().scaledToFit()
                    .shadow(color: slot.done ? Color(hex: 0xFFD27A).opacity(0.85) : .clear, radius: 7)
                Text(slot.juz.ar)
                    .font(Typo.display(12.5))
                    .foregroundStyle(slot.done ? Palette.edge : Color(hex: 0xF6E7C8))
                    .padding(.bottom, 9)
            }
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottomTrailing) {
                if let owner {
                    Avatar(name: owner.name, colorIndex: ownerIndex, kind: owner.avatar.flatMap(AvatarKind.init(rawValue:)),
                           size: 15, ring: Palette.card)
                        .offset(x: 2, y: 4)
                }
            }
            .padding(.vertical, 3)
            .background {
                if mine && !slot.done {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Palette.saffron, lineWidth: 2.5)
                        .padding(.horizontal, 3)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.Reader.juz(slot.juz))
        .accessibilityValue(slot.done ? Copy.Circle.legendRead : (owner?.name ?? Copy.Circle.legendFree))
    }
}

/// What the windows mean, in one quiet line.
struct HouseLegend: View {
    var body: some View {
        HStack(spacing: 14) {
            item(Image(Art.windowLit), Copy.Circle.legendRead)
            item(Image(Art.windowDark), Copy.Circle.legendMine, ring: true)
            item(Image(Art.windowDark), Copy.Circle.legendOthers)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func item(_ image: Image, _ label: String, ring: Bool = false) -> some View {
        HStack(spacing: 5) {
            image.resizable().scaledToFit().frame(height: 18)
                .padding(2)
                .overlay { if ring { RoundedRectangle(cornerRadius: 5).stroke(Palette.saffron, lineWidth: 2) } }
            Text(label).font(Typo.small).foregroundStyle(Palette.ink2)
        }
    }
}

/// «جزؤك التالي»: stands on the foot of the house wall. My next unread juz and one button to read
/// it; when mine are all done, an offer to help with someone else's.
struct NextJuzCard: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    var openReaderAt: (Int) -> Void
    var open: (JuzSlot) -> Void

    var body: some View {
        let next = model.circles.nextJuz(in: circle)
        let help = circle.khatmah.first { !$0.done && $0.memberID != model.circles.myID }
        HStack(spacing: 12) {
            if let next {
                let pages = model.quran.pages(inJuz: next.juz)
                VStack(alignment: .leading, spacing: 3) {
                    Text(Copy.Circle.nextJuz).font(Typo.smallBold).foregroundStyle(Palette.ink2)
                    Text(Copy.Reader.juz(next.juz)).font(Typo.display(20)).foregroundStyle(Palette.ink)
                    Text(Copy.Circle.pageRange(pages.lowerBound, pages.upperBound)).font(Typo.small).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 0)
                Button(Copy.Circle.readJuz) { openReaderAt(pages.lowerBound) }
                    .buttonStyle(PrimaryButtonStyle(height: 46, radius: 15))
                    .frame(width: 128)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Copy.Circle.allMineDone).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Text(help == nil ? Copy.Circle.khatmahAlmost : Copy.Circle.helpBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer(minLength: 0)
                if let help {
                    Button(Copy.Circle.helpButton) { open(help) }
                        .buttonStyle(SecondaryButtonStyle())
                        .frame(width: 110)
                }
            }
        }
        .sticker(padding: 14, radius: Metrics.cardRadius, lift: 4)
    }
}

/// Tapping a window: which juz it is, whose it is, and what I can do with it.
struct JuzSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let circle: ReadingCircle
    let juz: Int
    var read: (Int) -> Void

    var body: some View {
        // Re-read the slot from the live circle so the sheet updates after an action.
        let live = model.circles.circles.first { $0.id == circle.id } ?? circle
        let slot = live.khatmah.first { $0.juz == juz } ?? JuzSlot(juz: juz, memberID: nil, done: false)
        let me = model.circles.myID
        let owner = live.members.firstIndex { $0.id == slot.memberID }
        let pages = model.quran.pages(inJuz: juz)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(slot.done ? Art.windowLit : Art.windowDark).resizable().scaledToFit().frame(height: 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text(Copy.Reader.juz(juz)).font(Typo.display(24)).foregroundStyle(Palette.ink)
                    Text(Copy.Circle.pageRange(pages.lowerBound, pages.upperBound)).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                Spacer()
            }
            HStack(spacing: 8) {
                if let owner {
                    let m = live.members[owner]
                    Avatar(name: m.name, colorIndex: owner, kind: m.avatar.flatMap(AvatarKind.init(rawValue:)), size: 26, ring: nil)
                    Text(m.id == me ? Copy.Circle.yours : Copy.Circle.with(m.name)).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                } else {
                    Text(Copy.Circle.legendFree).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                }
                Spacer()
                if slot.done { Badge(text: Copy.Circle.legendRead, fill: Palette.palmSoft, icon: "checkmark") }
            }
            Spacer(minLength: 0)
            if slot.memberID == me {
                if slot.done {
                    Button(Copy.Circle.undo) { model.circles.toggleJuz(juz, in: live.id) }
                        .buttonStyle(SecondaryButtonStyle())
                } else {
                    Button(Copy.Circle.readJuz) { read(pages.lowerBound) }
                        .buttonStyle(PrimaryButtonStyle())
                    HStack {
                        Button(Copy.Circle.markJuzRead) { model.circles.toggleJuz(juz, in: live.id); dismiss() }
                        Spacer()
                        Button(Copy.Circle.release) { model.circles.releaseJuz(juz, in: live.id) }
                    }
                    .buttonStyle(QuietButtonStyle())
                }
            } else if !slot.done {
                Button(Copy.Circle.take) { model.circles.takeJuz(juz, in: live.id) }
                    .buttonStyle(PrimaryButtonStyle())
                Text(Copy.Circle.takeNote).font(Typo.small).foregroundStyle(Palette.ink2)
            }
        }
        .padding(22)
        .environment(\.layoutDirection, .rightToLeft)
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
                    model.circles.create(name: name.isEmpty ? Copy.Circle.title : name,
                                         myName: display.isEmpty ? Copy.Circle.you : display,
                                         avatar: avatar.rawValue,
                                         dedication: dedication.isEmpty ? nil : dedication,
                                         premium: model.isPremium)
                    model.circles.reportProgress(day: model.today, pages: model.pagesReadToday, target: model.targetToday, streak: model.streak)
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
    @Environment(\.dismiss) private var dismiss
    @State var code: String
    @State private var myName = ""
    @State private var avatar: AvatarKind = .son
    @State private var joining = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(Copy.Circle.joinButton).font(Typo.display(28)).foregroundStyle(Palette.ink)
                TextField("K7Q2MX", text: $code)
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
                    .environment(\.layoutDirection, .leftToRight)
                TextField(Copy.Circle.yourName, text: $myName)
                    .font(Typo.body)
                    .padding(14)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.edge.opacity(0.85), lineWidth: 1.5))
                Text("صورتك في الحلقة").font(Typo.captionBold).foregroundStyle(Palette.ink2)
                AvatarPicker(selection: $avatar)
                if let message { Text(message).font(Typo.caption).foregroundStyle(Palette.red) }
                Button {
                    joining = true
                    Task {
                        let name = myName.trimmingCharacters(in: .whitespaces)
                        if !name.isEmpty { model.settings.displayName = name }
                        model.settings.avatar = avatar.rawValue
                        let ok = await model.circles.join(code: code, myName: name.isEmpty ? Copy.Circle.you : name,
                                                          avatar: avatar.rawValue)
                        joining = false
                        if ok {
                            model.circles.reportProgress(day: model.today, pages: model.pagesReadToday,
                                                         target: model.targetToday, streak: model.streak)
                            dismiss()
                        } else {
                            message = model.circles.lastError
                        }
                    }
                } label: {
                    if joining { ProgressView().tint(Palette.edge) } else { Text(Copy.Circle.joinAction) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(code.count < 6 || joining)
                .padding(.top, 6)
                Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.ink2)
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
}
