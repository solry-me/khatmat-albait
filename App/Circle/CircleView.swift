import SwiftUI
import WirdCore

struct CircleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    @Binding var pendingJoinCode: String?
    var openReaderAt: (Int) -> Void = { _ in }
    @State private var creating = false
    @State private var joining = false

    var body: some View {
        let phase = model.skyPhase(system: systemScheme)
        NavigationStack {
            Group {
                if let circle = model.circles.primary {
                    CircleDetail(circle: circle, phase: phase, openReaderAt: openReaderAt)
                } else {
                    emptyState(phase: phase)
                }
            }
            .background(Palette.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $creating) { CreateCircleSheet().paperSheet() }
            .sheet(isPresented: $joining) { JoinCircleSheet(code: pendingJoinCode ?? "").paperSheet() }
            .onChange(of: pendingJoinCode) { _, code in if code != nil { joining = true } }
            .task {
                if ScreenshotMode.screen == "circle-create" { creating = true }
                if ScreenshotMode.screen == "circle-join" { joining = true }
            }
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
        // Like Today, the house follows the hour: after Maghrib its page turns to the night theme.
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
    }

    /// No house yet: the family's own house, all thirty windows still dark and the door closed,
    /// waiting for its people. The same painting the house tab shows once it exists.
    private func emptyState(phase: SkyPhase) -> some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    let width = geo.size.width
                    let window: CGFloat = 22
                    ZStack(alignment: .top) {
                        HousePainting(phase: phase)
                        Text(Copy.Circle.createTitle)
                            .font(Typo.screenTitle).foregroundStyle(phase.onSky)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, geo.safeAreaInsets.top + 10)
                            .padding(.horizontal, Metrics.gutter)
                        WindowGrid(circle: Self.emptyHouse, myID: "", phase: phase, windowHeight: window, live: false)
                            .padding(.horizontal, 22)
                            .padding(.top, HouseLayout.gridTop(width))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        HouseDoor(phase: phase, open: false, height: HouseLayout.doorHeight(window: window))
                            .padding(.top, HouseLayout.doorTop(width: width, window: window))
                    }
                    .frame(height: HouseLayout.height(width: width, window: window))
                    Rectangle().fill(Palette.edge).frame(height: 2)

                    VStack(spacing: 0) {
                        Text(Copy.Circle.createBody)
                            .font(Typo.body).foregroundStyle(Palette.ink2)
                            .multilineTextAlignment(.center).lineSpacing(4)
                            .padding(.horizontal, 12)
                        Button(Copy.Circle.createButton) { creating = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.top, 20)
                        Button(Copy.Circle.joinButton) { joining = true }
                            .buttonStyle(SecondaryButtonStyle())
                            .padding(.top, 8)
                        Text(Copy.Circle.privacy)
                            .font(Typo.small).foregroundStyle(Palette.ink2)
                            .multilineTextAlignment(.center)
                            .padding(.top, 14).padding(.horizontal, 20)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 18)
                    .padding(.bottom, 24)
                }
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
        }
    }

    /// Thirty unread juz with nobody in them yet: every window dark.
    private static let emptyHouse = ReadingCircle(id: "", name: "", code: "", members: [],
                                                  khatmah: KhatmahSplit.assign(memberIDs: []))
}

struct CircleDetail: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    let phase: SkyPhase
    var openReaderAt: (Int) -> Void
    @State private var inviteCard: Image?
    @State private var selected: JuzSlot?
    /// A family member whose windows stand out (tap their picture).
    @State private var highlight: String?
    @State private var copied = false
    @State private var settingsOpen = false

    var body: some View {
        let myID = model.circles.myID
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // The painted house front in the light of the hour: the family's name in its sky,
                    // one window per juz on its wall.
                    let width = geo.size.width
                    ZStack(alignment: .top) {
                        HousePainting(phase: phase)
                        header
                            .padding(.top, geo.safeAreaInsets.top + 6)
                            .padding(.horizontal, Metrics.gutter)
                        WindowGrid(circle: circle, myID: myID, phase: phase, highlight: highlight, windowHeight: 42) { selected = $0 }
                            .padding(.horizontal, 22)
                            .padding(.top, HouseLayout.gridTop(width))
                        HouseDoor(phase: phase, open: model.isWirdDone, height: HouseLayout.doorHeight(window: 42))
                            .padding(.top, HouseLayout.doorTop(width: width, window: 42))
                    }
                    .frame(height: HouseLayout.height(width: width, window: 42))
                    Rectangle().fill(Palette.edge).frame(height: 2)

                    if let error = model.circles.lastError {
                        Text(error).font(Typo.small).foregroundStyle(Palette.ink2)
                            .padding(.horizontal, Metrics.gutter).padding(.top, 12)
                    }
                    NextJuzCard(circle: circle, openReaderAt: openReaderAt) { selected = $0 }
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.top, 16)

                    HouseLegend()
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader(title: Copy.Circle.familyTitle,
                                      trailing: Copy.Home.circleSummary(circle.doneTodayCount, circle.members.count))
                            .padding(.top, 26)
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(Array(circle.members.enumerated()), id: \.element.id) { i, m in
                                    FamilyMember(member: m, index: i, isMe: m.id == myID, selected: highlight == m.id) {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                            highlight = highlight == m.id ? nil : m.id
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, Metrics.gutter)
                        }
                        .scrollIndicators(.hidden)
                        .padding(.horizontal, -Metrics.gutter)
                        .padding(.top, 10)
                        .sensoryFeedback(.selection, trigger: highlight)

                        Group {
                            if let id = highlight, let m = circle.members.first(where: { $0.id == id }) {
                                let theirs = circle.khatmah.filter { $0.memberID == id }
                                // Whose windows are lit, and the way back to everyone's.
                                HStack(spacing: 12) {
                                    Text(Copy.Circle.memberJuz(m.id == myID ? nil : m.name, theirs.filter(\.done).count, theirs.count))
                                        .font(Typo.captionBold).foregroundStyle(Palette.ink)
                                    Button(Copy.Circle.showAll) {
                                        withAnimation(.spring(response: 0.35)) { highlight = nil }
                                    }
                                    .font(Typo.captionBold).foregroundStyle(Palette.blue)
                                    .buttonStyle(.plain)
                                }
                            } else {
                                Text(Copy.Circle.tapMemberHint).font(Typo.small).foregroundStyle(Palette.ink3)
                            }
                        }
                        .padding(.top, 8)

                        if !circle.code.isEmpty {
                            codeChip.padding(.top, 16)

                            ShareLink(item: Copy.Circle.inviteMessage(code: circle.code, link: model.circles.inviteURL(for: circle).absoluteString)) {
                            Label(Copy.Circle.invite, systemImage: "paperplane.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle(fill: Palette.whatsapp, text: .white))
                        .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
                            .padding(.top, 20)
                        }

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
        .sensoryFeedback(.success, trigger: circle.juzDoneCount)
        .task(id: circle) { inviteCard = circle.code.isEmpty ? nil : InviteCard.render(circle) }
        .sheet(isPresented: $settingsOpen) { HouseSettingsSheet(circleID: circle.id).paperSheet() }
        .sheet(item: $selected) { slot in
            JuzSheet(circle: circle, juz: slot.juz) { page in
                selected = nil
                openReaderAt(page)
            }
            .presentationDetents([.height(450)])
            .paperSheet()
        }
        .onAppear {
            if ScreenshotMode.screen?.hasPrefix("juz") == true {
                selected = circle.khatmah.first { $0.memberID == myID && !$0.done }
            }
            if ScreenshotMode.screen == "circle-settings" { settingsOpen = true }
            if ScreenshotMode.screen?.hasPrefix("circle-member") == true {
                highlight = circle.members.dropFirst().first?.id
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(circle.name).font(Typo.screenTitle).foregroundStyle(phase.onSky)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if let dedication = circle.dedication, !dedication.isEmpty {
                    Text(dedication).font(Typo.display(15, bold: false)).foregroundStyle(phase.dedication)
                }
                // Progress is "going" (soft saffron); solid saffron is for light and the streak.
                Badge(text: Copy.Circle.juzDone(circle.juzDoneCount), tone: .going)
                    .padding(.top, 6)
                if circle.khatmahsCompleted > 0 {
                    Badge(text: Copy.Circle.completedCount(circle.khatmahsCompleted), tone: .done)
                }
            }
            Spacer()
            // Settings look the same everywhere: Home's brick gear tile (sky is for back and close).
            HeaderTile(color: Palette.brick, action: { settingsOpen = true }) {
                Image(systemName: "gearshape.fill").font(.system(size: 20, weight: .bold))
            }
            .accessibilityLabel(Copy.Circle.settings)
        }
    }

    /// The invite code on a little paper tag; a tap copies it.
    private var codeChip: some View {
        Button {
            UIPasteboard.general.string = circle.code
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc").font(.system(size: 11, weight: .bold))
                if copied {
                    Text(Copy.Circle.codeCopied).font(Typo.smallBold)
                } else {
                    Text(Copy.Circle.formattedCode(circle.code)).font(.system(size: 13, weight: .heavy, design: .monospaced)).tracking(2)
                }
            }
        }
        .buttonStyle(SecondaryButtonStyle(height: 44, radius: 14))
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.success, trigger: copied) { _, new in new }
        .accessibilityLabel("\(Copy.Circle.codeLabel) \(circle.code)")
        .accessibilityHint(Copy.Circle.copyHint)
    }
}

/// The house for the shareable card: the night painting with the lit windows, drawn still.
struct HouseView: View {
    let circle: ReadingCircle
    var phase: SkyPhase = .night
    var width: CGFloat = 348

    var body: some View {
        let height = HouseLayout.height(width: width, window: 36)
        ZStack(alignment: .top) {
            HousePainting(phase: phase, live: false)
            WindowGrid(circle: circle, myID: "", phase: phase, windowHeight: 36, live: false)
                .padding(.horizontal, 16)
                .padding(.top, HouseLayout.gridTop(width))
            HouseDoor(phase: phase, open: false, height: HouseLayout.doorHeight(window: 36))
                .padding(.top, HouseLayout.doorTop(width: width, window: 36))
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous).strokeBorder(Palette.edge, lineWidth: 2))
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
                    Text(help == nil ? Copy.Circle.completed : Copy.Circle.helpBody).font(Typo.caption).foregroundStyle(Palette.ink2)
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
    @State private var openedRound: Int?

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
                CloseTile { dismiss() }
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
                if slot.done { Badge(text: Copy.Circle.legendRead, tone: .done, icon: "checkmark") }
            }
            Spacer(minLength: 0)
            if live.khatmahsCompleted != (openedRound ?? circle.khatmahsCompleted) {
                Text(Copy.Circle.completed).font(Typo.bodyBold).foregroundStyle(Palette.ink)
            } else if slot.memberID == me {
                if slot.done {
                    Button(Copy.Circle.undo) { model.circles.toggleJuz(juz, in: live.id) }
                        .buttonStyle(SecondaryButtonStyle())
                } else {
                    // Three real buttons, strongest first: read it, say it's read, give it back.
                    Button(Copy.Circle.readJuz) { read(pages.lowerBound) }
                        .buttonStyle(PrimaryButtonStyle())
                    Button(Copy.Circle.markJuzRead) { model.circles.toggleJuz(juz, in: live.id); dismiss() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button(Copy.Circle.release) { model.circles.releaseJuz(juz, in: live.id) }
                        .buttonStyle(QuietButtonStyle())
                        .frame(maxWidth: .infinity)
                    Text(Copy.Circle.autoNote).font(Typo.small).foregroundStyle(Palette.ink2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            } else if !slot.done {
                Button(Copy.Circle.take) { model.circles.takeJuz(juz, in: live.id) }
                    .buttonStyle(PrimaryButtonStyle())
                Text(Copy.Circle.takeNote).font(Typo.small).foregroundStyle(Palette.ink2)
            }
        }
        .onAppear { if openedRound == nil { openedRound = circle.khatmahsCompleted } }
        .padding(22)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// One of the family in the strip under the house: picture ringed by today's progress, a check
/// when today's reading is done. Tapping highlights their windows.
struct FamilyMember: View {
    let member: CircleMember
    let index: Int
    let isMe: Bool
    let selected: Bool
    var tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: 5) {
                ZStack {
                    Circle().stroke(Palette.line, lineWidth: 4)
                    Circle().trim(from: 0, to: member.progress)
                        .stroke(member.isDoneToday ? Palette.palm : Palette.saffron, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Avatar(name: member.name, colorIndex: index, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 42, ring: nil)
                }
                .frame(width: 54, height: 54)
                .overlay(alignment: .bottomTrailing) {
                    if member.isDoneToday { CheckDot(kind: .done, size: 20) }
                }
                Text(isMe ? Copy.Circle.you : member.name)
                    .font(Typo.ui(12.5, .bold)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(member.isDoneToday ? Copy.Common.done : Copy.Home.progress(member.todayPages, member.todayTarget))
                    .font(Typo.small).foregroundStyle(Palette.ink2)
            }
            .frame(width: 76)
            .padding(.vertical, 10)
            // Chosen as everywhere: the chosen face and a saffron outline (OptionBackground's look).
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(selected ? Palette.chosen : Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(selected ? Palette.saffron.edgeShade : Palette.line, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                ScreenHeader(title: Copy.Circle.createTitle, tile: .close({ dismiss() })).padding(.bottom, 4)
                FormField(label: Copy.Circle.nameLabel) { FieldBox(placeholder: Copy.Circle.namePlaceholder, text: $name) }
                FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $myName) }
                FormField(label: Copy.Circle.avatarTitle) { AvatarPicker(selection: $avatar) }
                FormField(label: Copy.Circle.dedicationLabel) { FieldBox(placeholder: Copy.Circle.dedicationPlaceholder, text: $dedication) }
                Button(Copy.Circle.createButton) {
                    let display = myName.isEmpty ? model.settings.displayName : myName
                    if !myName.isEmpty { model.settings.displayName = myName }
                    model.settings.avatar = avatar.rawValue
                    model.circles.create(name: name.isEmpty ? Copy.Circle.defaultName : name,
                                         myName: display.isEmpty ? Copy.Circle.you : display,
                                         avatar: avatar.rawValue,
                                         dedication: dedication.isEmpty ? nil : dedication,
                                         premium: model.isPremium)
                    model.circles.reportProgress(day: model.today, pages: model.pagesReadToday, target: model.state.pausedDays.contains(model.today) ? 0 : model.targetToday, streak: 0)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
            }
            .padding(24)
        }
        .background(Palette.sheet.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .onAppear {
            myName = model.settings.displayName
            avatar = AvatarKind(rawValue: model.settings.avatar ?? "") ?? .son
        }
    }

}

/// A form field's name above it: it stays while you type, unlike a placeholder.
struct FormField<Field: View>: View {
    let label: String
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(Typo.captionBold).foregroundStyle(Palette.ink2)
            field
        }
    }
}

/// The one text box: card fill, control edge, an example as the placeholder.
struct FieldBox: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(placeholder, text: $text)
            .font(Typo.body)
            .padding(14)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.edge, lineWidth: 2))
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
                ScreenHeader(title: Copy.Circle.joinButton, tile: .close({ dismiss() })).padding(.bottom, 4)
                FormField(label: Copy.Circle.codeLabel) {
                    TextField(Copy.Circle.codePlaceholder, text: Binding(
                        get: { Copy.Circle.formattedCode(code) },
                        set: { code = String($0.uppercased().filter { !$0.isWhitespace && $0 != "-" }.prefix(8)) }
                    ))
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.center)
                        .padding(14)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.edge, lineWidth: 2))
                        .environment(\.layoutDirection, .leftToRight)
                }
                FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $myName) }
                FormField(label: Copy.Circle.avatarTitle) { AvatarPicker(selection: $avatar) }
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
                                                         target: model.state.pausedDays.contains(model.today) ? 0 : model.targetToday, streak: 0)
                            dismiss()
                        } else {
                            message = model.circles.lastError
                        }
                    }
                } label: {
                    if joining { ProgressView().tint(Palette.onAccent) } else { Text(Copy.Circle.joinAction) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(code.filter { !$0.isWhitespace && $0 != "-" }.count < 8 || joining)
                .padding(.top, 6)
                Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.ink2)
            }
            .padding(24)
        }
        .background(Palette.sheet.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .onAppear {
            myName = model.settings.displayName
            avatar = AvatarKind(rawValue: model.settings.avatar ?? "") ?? .son
        }
    }
}

struct HouseSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let circleID: String
    @State private var leaving = false
    @State private var rotating = false
    @State private var removing: CircleMember?
    @State private var busy = false

    var body: some View {
        let circle = model.circles.circles.first { $0.id == circleID }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Circle.settings, tile: .close { dismiss() })
                if let circle {
                    Text(circle.name).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    if circle.ownerID == model.circles.myID {
                        Button(Copy.Circle.rotateCode) { rotating = true }
                            .buttonStyle(SecondaryButtonStyle())
                        GroupCard {
                            ForEach(circle.members.filter { $0.id != model.circles.myID }) { member in
                                ListRow(title: member.name) {
                                    Avatar(name: member.name, colorIndex: 0, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 36, ring: nil)
                                } trailing: {
                                    Button(Copy.Circle.remove) { removing = member }
                                        .buttonStyle(QuietButtonStyle())
                                }
                            }
                        }
                    }
                    Button(Copy.Circle.leave) { leaving = true }
                        .buttonStyle(SecondaryButtonStyle())
                }
                if let error = model.circles.lastError { Text(error).font(Typo.small).foregroundStyle(Palette.ink2) }
            }
            .padding(24)
            .disabled(busy)
        }
        .background(Palette.sheet.ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft)
        .confirmationDialog(Copy.Circle.leaveConfirm, isPresented: $leaving, titleVisibility: .visible) {
            Button(Copy.Circle.leave, role: .destructive) { model.circles.leave(circleID); dismiss() }
        } message: { Text(Copy.Circle.leaveBody) }
        .confirmationDialog(Copy.Circle.rotateCode, isPresented: $rotating, titleVisibility: .visible) {
            Button(Copy.Circle.rotateCode) { perform { await model.circles.rotateCode(circleID) } }
        } message: { Text(Copy.Circle.rotateBody) }
        .confirmationDialog(removing.map { Copy.Circle.removeConfirm($0.name) } ?? Copy.Circle.remove,
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            if let member = removing {
                Button(Copy.Circle.remove, role: .destructive) { perform { await model.circles.removeMember(member.id, from: circleID) } }
            }
        }
    }

    private func perform(_ work: @escaping @MainActor () async -> Void) {
        busy = true
        Task { await work(); busy = false }
    }
}
