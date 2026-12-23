import SwiftUI
import WirdCore

struct CircleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    @Binding var pendingJoinCode: String?
    var openReaderAt: (Int) -> Void = { _ in }
    @State private var creating = false
    @State private var joining = false
    /// On screen: a sync can fail while another tab is open.
    @State private var shown = false

    var body: some View {
        let phase = model.skyPhase(system: systemScheme)
        let moment = model.skyMoment(system: systemScheme)
        NavigationStack {
            Group {
                // The house chosen in «بيوتي», or opened from Home or the reader.
                if let circle = model.circles.current {
                    CircleDetail(circle: circle, moment: moment, openReaderAt: openReaderAt,
                                 startCreate: { creating = true }, startJoin: { joining = true })
                        .id(circle.id)
                } else {
                    emptyState(moment: moment)
                }
            }
            .paintedPage()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $creating) { CreateCircleSheet().paperSheet() }
            .sheet(isPresented: $joining) { JoinCircleSheet(pendingJoinCode: $pendingJoinCode).paperSheet() }
            .onChange(of: pendingJoinCode) { _, code in if code != nil { joining = true } }
            .task {
                if ScreenshotMode.screen == "circle-create" { creating = true }
                if ScreenshotMode.screen == "circle-join" { joining = true }
            }
            // An error stands among the cards, under whatever sheet asked for the change. (Joining says its own.)
            .onChange(of: model.circles.lastError) { _, error in
                if shown && !joining { VoiceOver.say(error) }
                if shown { model.circles.noticeSeen() }
            }
            .onDisappear { shown = false }
            .onAppear {
                shown = true
                model.circles.noticeSeen()
                // Straight from onboarding: build the house, or join one with a code.
                let intent = model.settings.pendingIntent
                model.settings.pendingIntent = nil
                if pendingJoinCode != nil || intent == "join" {
                    joining = true
                } else if intent == "family", model.circles.primary == nil {
                    creating = true
                }
            }
            // While the house is on screen, keep it in step with the family.
            .task {
                while !Task.isCancelled {
                    await model.circles.refresh()
                    // Gone to another tab while it was asking: what it learned hasn't been seen.
                    if shown { model.circles.noticeSeen() }
                    // Longer while the server keeps failing, and back to normal as soon as any sync works.
                    var waited: TimeInterval = 0
                    repeat {
                        try? await Task.sleep(for: .seconds(SyncPace.usual))
                        waited += SyncPace.usual
                    } while !Task.isCancelled && waited < model.circles.pollPause
                }
            }
        }
        // Like Today, the house follows the hour: after Maghrib its page turns to the night theme.
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
    }

    /// No house yet: the majlis in the light of the hour, its cushions waiting, the title on its
    /// wall; then what a family house is and the two ways in.
    private func emptyState(moment: SkyMoment) -> some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        MajlisScene(moment: moment)
                            .frame(height: geo.size.width * 0.94)
                        Text(Copy.Circle.emptyTitle)
                            .font(Typo.screenTitle).foregroundStyle(Palette.ink)
                            .accessibilityAddTraits(.isHeader)
                            .shadow(color: (moment.dominant.isDark ? Color.black : Color.white).opacity(0.35), radius: 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, geo.safeAreaInsets.top + 10)
                            .padding(.horizontal, Metrics.gutter)
                            .environment(\.colorScheme, moment.dominant.isDark ? .dark : .light)
                    }
                    VStack(spacing: 0) {
                        PendingLeave()
                        if let error = model.circles.lastError {
                            Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft)
                        }
                        // Straight on the wash, so softened ink (GLASS.md), not grey ink 2.
                        Text(Copy.Circle.createBody)
                            .font(Typo.body).foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.center).lineSpacing(4)
                            .padding(.horizontal, 12)
                        Button(Copy.Circle.createButton) { creating = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.top, 20)
                        Button(Copy.Circle.joinButton) { joining = true }
                            .buttonStyle(SecondaryButtonStyle())
                            .padding(.top, 8)
                        Text(Copy.Circle.privacy)
                            .font(Typo.small).foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(.top, 14).padding(.horizontal, 20)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .statusBarScrim()
            .tabBarScrim()
        }
    }
}

private struct PendingLeave: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.circles.leaving {
            if !model.circles.writeFailed {
                Text(model.circles.leaveRejected ? Copy.Circle.leaveRejected : Copy.Circle.leaving)
                    .font(Typo.small).foregroundStyle(Palette.inkSoft)
            }
            Button(Copy.Circle.retryLeave) { Task { await model.circles.refresh() } }
                .buttonStyle(QuietButtonStyle())
        }
    }
}

/// The family's house: its majlis at the top (the cushions in a circle around the mushaf, in
/// Home's hour), the family's name on its wall, the shared khatmah and the family today. The
/// faces come first when space is tight, inviting as the last face. Who holds which juz, the code and the
/// card are one tap away in the details. The big button for your next juz floats above the tab bar
/// as Home's main button does. (owner, 15 Dec 2026: better layout and picture; 18 Dec: the button
/// was squeezed between the cards.)
struct CircleDetail: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    let moment: SkyMoment
    var openReaderAt: (Int) -> Void
    var startCreate: () -> Void
    var startJoin: () -> Void
    @State private var selected: JuzSlot?
    @State private var settingsOpen = false
    /// What «بيوتي» asked for, done once the settings sheet is out of the way.
    @State private var houseChoice: HouseChoice?
    @State private var detailsOpen = false
    @State private var reviewSlot: JuzSlot?
    @State private var heightThroughCards: CGFloat = 0
    @State private var actionHeight: CGFloat = 0

    var body: some View {
        let myID = model.circles.myID
        let next = model.circles.nextJuz(in: circle)
        let help = circle.helpPart(for: myID)
        let inviteText: String? = circle.code.isEmpty ? nil
            : Copy.Circle.inviteMessage(code: circle.code, link: model.circles.inviteURL(for: circle).absoluteString)
        // A house of one: inviting is what it needs, so that is its big button, and reading a part
        // the quieter one. It offered all thirty parts to one person, the invitation a small seat.
        let alone = circle.members.count == 1 && inviteText != nil
        let family = Group {
            if alone {
                AloneCard(next: next) { selected = $0 }
            } else {
                FamilyToday(circle: circle, myID: myID, inviteText: inviteText, openDetails: { detailsOpen = true })
            }
        }
        GeometryReader { geo in
            // The majlis extends behind the status bar. The action (including its bottom gap)
            // takes room only while there's a juz to read.
            let available = geo.size.height + geo.safeAreaInsets.top - (next == nil && !alone ? 0 : actionHeight)
            let familyFirst = heightThroughCards > available
            ScrollView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        MajlisScene(moment: moment)
                            .frame(height: geo.size.width * 0.94)
                        if !moment.dominant.isDark {
                            // By day a soft light falls from the top behind the title: dark ink
                            // crossed a dark ceiling beam at 2.2:1 (r39 #6). Gone before the window.
                            LinearGradient(colors: [Color(hex: 0xFFFCF5).opacity(0.42), Color(hex: 0xFFFCF5).opacity(0)],
                                           startPoint: .top, endPoint: .bottom)
                                .frame(height: geo.safeAreaInsets.top + 96)
                                // On up with the ceiling, so no edge shows when the page is pulled down.
                                .overlay(alignment: .top) {
                                    Color(hex: 0xFFFCF5).opacity(0.42).frame(height: SkyAbove.height).offset(y: -SkyAbove.height)
                                }
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                        header(dark: moment.dominant.isDark)
                            .padding(.top, geo.safeAreaInsets.top + 6)
                            .padding(.horizontal, Metrics.gutter)
                    }
                    VStack(spacing: 12) {
                        PendingLeave()
                        if !circle.code.isEmpty && !model.circles.sharesProgress(circle.id) {
                            Text(Copy.Circle.sharingPaused).font(Typo.small).foregroundStyle(Palette.inkSoft)
                            Button(Copy.Circle.enableSharing) { model.circles.enableSharing(circle.id) }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                        if familyFirst { family }
                        KhatmahCard(circle: circle, myID: myID)
                        // Your next juz is the floating button (below); with yours all read, the
                        // offer to help sits here as a card.
                        if next == nil, let help, circle.juzDoneCount < 30 {
                            HelpRow { selected = help }
                        }
                        if let error = model.circles.lastError {
                            Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if !familyFirst { family }
                    }
                    .padding(.top, -HouseScene.overlap)
                    .padding(.horizontal, Metrics.gutter)
                }
                // This height includes any notices and offer to help, and is independent of card order.
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heightThroughCards = $0 }
                Color.clear.frame(height: 24).accessibilityHidden(true)
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .statusBarScrim()
            .tabBarScrim()
            // Your next juz floats above the tab bar, where Home's main button is (it sat squeezed
            // between the khatmah and the family: the owner, 18 Dec 2026).
            .floatingAction {
                Group {
                    if alone, let inviteText {
                        ShareLink(item: inviteText) { Label(Copy.Circle.invite, systemImage: "person.badge.plus") }
                            .buttonStyle(PrimaryButtonStyle())
                            .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
                    } else if let next {
                        Button { selected = next } label: {
                            Label(Copy.Circle.readJuzN(next.juz), systemImage: "book.closed.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, Metrics.gutter).padding(.bottom, 14)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { actionHeight = $0 }
            }
        }
        .sensoryFeedback(.success, trigger: circle.juzDoneCount)
        .onChange(of: circle.juzDoneCount) { old, new in if new > old { GroundGlow.shared.swell() } }
        .sheet(isPresented: $settingsOpen, onDismiss: {
            guard let choice = houseChoice else { return }
            houseChoice = nil
            switch choice {
            case .house(let id): model.circles.select(id)
            case .create: startCreate()
            case .join: startJoin()
            }
        }) {
            HouseSettingsSheet(circleID: circle.id) { choice in
                houseChoice = choice
                settingsOpen = false
            }
            .paperSheet()
        }
        .sheet(isPresented: $detailsOpen, onDismiss: {
            // Present the same juz sheet as the main action once Details is out of the way.
            if let reviewSlot {
                selected = reviewSlot
                self.reviewSlot = nil
            }
        }) {
            FamilyDetailsSheet(circle: circle) { slot in
                reviewSlot = slot
                detailsOpen = false
            }
            .paperSheet()
        }
        .sheet(item: $selected) { slot in
            JuzSheet(circle: circle, juz: slot.juz) { page in
                selected = nil
                openReaderAt(page)
            }
            .paperSheet()
        }
        .onAppear {
            if ScreenshotMode.screen == "juz-help" || ScreenshotMode.screen == "juz-transfer" {
                selected = circle.helpPart(for: myID)
            } else if ScreenshotMode.screen?.hasPrefix("juz") == true {
                selected = circle.khatmah.first { $0.memberID == myID && !$0.done }
            }
            if ScreenshotMode.screen?.hasPrefix("circle-settings") == true || ScreenshotMode.screen?.hasPrefix("circle-houses") == true {
                settingsOpen = true
            }
            if ScreenshotMode.screen == "circle-details" || ScreenshotMode.screen == "circle-details-free" { detailsOpen = true }
        }
    }

    /// The family's name over the sky, and the settings tile (Home's brick gear). Its ink follows
    /// the sky behind it, as Home's date does.
    private func header(dark: Bool) -> some View {
        let title = Text(circle.name)
            .font(Typo.screenTitle).foregroundStyle(Palette.ink)
            .accessibilityAddTraits(.isHeader)
        let settings = GlassIconButton(symbol: "gearshape.fill", label: Copy.Circle.settings) { settingsOpen = true }
        return ViewThatFits(in: .horizontal) {
            HStack {
                title.fixedSize()
                    .shadow(color: (dark ? Color.black : Color.white).opacity(0.35), radius: 6)
                Spacer()
                settings
            }
            VStack(alignment: .trailing, spacing: 8) {
                settings
                // The long title may run beyond the wall. Give it the shared card face
                // and leave clearance for the first card overlapping the painting.
                title.fixedSize(horizontal: false, vertical: true)
                    .panel()
            }
            .padding(.bottom, HouseScene.overlap + 12)
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }
}

/// A house with no one in it yet but its owner: what happens when the family comes, and the part
/// that can be read meanwhile.
private struct AloneCard: View {
    let next: JuzSlot?
    var read: (JuzSlot) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.Circle.aloneTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                NoteLine(text: Copy.Circle.aloneBody, size: 14, align: .leading)
            }
            if let next {
                Button(Copy.Circle.readJuzN(next.juz)) { read(next) }
                    .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
            }
        }
        .panel(padding: 16)
    }
}

/// When your own parts are all read and others' remain: a note and an offer to help with one.
private struct HelpRow: View {
    var help: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // The button under the words at accessibility sizes: in its 96 pt «أساعد» broke mid-word.
        let large = typeSize.isAccessibilitySize
        let row = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        row {
            VStack(alignment: .leading, spacing: 3) {
                Text(Copy.Circle.allMineDone).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                Text(Copy.Circle.helpBody).font(Typo.caption).foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !large { Spacer(minLength: 0) }
            Button(Copy.Circle.helpButton, action: help)
                .buttonStyle(SecondaryButtonStyle(height: 44, radius: 14, fullWidth: !large))
                .frame(width: large ? nil : 96)
        }
        .panel(padding: 16)
    }
}

/// The shared khatmah, a display: its name and dedication, one bar of how much is read, and under it
/// how many parts are read and which are yours. (Thirty pills, yours outlined in saffron, were too
/// many marks to read: the owner, 17 Dec 2026. Who holds which part is in the details.)
struct KhatmahCard: View {
    let circle: ReadingCircle
    let myID: String

    var body: some View {
        // A round starts over the moment the server accepts its last part (set_juz_done), so
        // finishing showed an empty bar and «قُرئ ٠ من ٣٠ جزءًا». Until the next round's first part
        // is read, the card keeps the khatmah just finished: a full bar and «تمّت الختمة». Thirty
        // read here but not yet accepted is only a count: the server may still refuse the last
        // tick, and a finish is never announced before it agrees (r37 #3).
        let finished = circle.juzDoneCount == 0 && circle.khatmahsCompleted > 0
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.Circle.khatmahTitle).font(Typo.display(19)).foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            if let d = circle.dedication, !d.isEmpty {
                Text(d).font(Typo.caption).foregroundStyle(Palette.inkSoft).padding(.top, 2)
            }
            JuzBar(circle: circle, myID: myID, showsFinished: finished).padding(.top, 14)
            let summary = Text(finished ? Copy.Circle.completed : Copy.Circle.juzReadSummary(circle.juzDoneCount))
                .font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
            let mine = circle.khatmah.filter { $0.memberID == myID }.map(\.juz).sorted()
            let parts = Text(Copy.Circle.myParts(mine)).font(Typo.small).foregroundStyle(Palette.inkSoft)
            // Just finished, the line's other end sends the news instead of naming your next parts
            // (a button of its own pushed the card under the floating one).
            let share = KhatmahShareButton(title: circle.name, line: Copy.Circle.cardFamilyLine, short: true)
                .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    summary.fixedSize()
                    if finished || !mine.isEmpty { Spacer(minLength: 0) }
                    if finished { share.fixedSize() } else if !mine.isEmpty { parts.fixedSize() }
                }
                VStack(alignment: .leading, spacing: finished ? 10 : 4) {
                    summary
                    if finished { share } else if !mine.isEmpty { parts }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 16)
    }
}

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

/// The details behind the family row: everyone with the parts they hold and how many are read,
/// rounds completed before, and the invitation (button, code, card).
struct FamilyDetailsSheet: View {
    @Environment(AppModel.self) private var model
    let circle: ReadingCircle
    var review: (JuzSlot) -> Void
    @State private var inviteCard: Image?
    @State private var copied = false

    var body: some View {
        let live = model.circles.circles.first { $0.id == circle.id } ?? circle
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
            HStack(spacing: 14) {
                codeChip(circle)
                if let card = inviteCard {
                    ShareLink(item: card, preview: SharePreview(circle.name, image: card)) {
                        Label(Copy.Circle.shareCard, systemImage: "photo")
                            .frame(minHeight: 44)       // as tall as the code beside it
                            .contentShape(Rectangle())
                    }
                    .font(Typo.captionBold).foregroundStyle(Palette.ink)
                    .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared, ["kind": "card"]) })
                }
            }
        }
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
                if copied {
                    Text(Copy.Circle.codeCopied).font(Typo.smallBold)
                } else {
                    Text(Copy.Circle.formattedCode(circle.code)).font(.system(.footnote, design: .monospaced, weight: .heavy)).tracking(2)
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
        .speaks(copied ? Copy.Circle.codeCopied : nil)
        .accessibilityLabel(Copy.Circle.codeLabel)
        // Letter by letter: read as a word it can't be passed on.
        .accessibilityValue(Text(verbatim: circle.code).speechSpellsOutCharacters())
        .accessibilityHint(Copy.Circle.copyHint)
    }
}

/// The family's khatmah as the shared bar. Silent: the words under it say the count (it was read twice).
struct JuzBar: View {
    let circle: ReadingCircle
    let myID: String
    /// The family tab keeps a just-finished khatmah full until the next round has a part read.
    var showsFinished = false

    var body: some View {
        KhatmahBar(fraction: showsFinished ? 1 : Double(circle.juzDoneCount) / Double(Quran.juzCount))
            .accessibilityHidden(true)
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
                    } label: {
                        Text(Copy.Circle.reviewParts).font(Typo.captionBold)
                            .foregroundStyle(Palette.amber)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .tint(Palette.amber)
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
            Avatar(name: member.name, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 42, ring: nil)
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

/// The house for the shareable card: Home's house at night, and the thirty parts under it.
struct HouseView: View {
    let circle: ReadingCircle
    var width: CGFloat = 348

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous)
        VStack(spacing: 12) {
            SkyPainting(moment: .still(.isha), size: CGSize(width: width, height: width * 0.62))
                .frame(width: width, height: width * 0.62)
                .clipShape(shape)
                .modifier(CardShadow())
            JuzBar(circle: circle, myID: "")
                .frame(width: width)
        }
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
    @State private var confirmingPaper = false
    /// The relative named when «أتولّى هذا الجزء» asked to move their part.
    @State private var transferFrom: CircleMember?
    /// The content's own height, so the sheet stops where the content does.
    @State private var fitHeight: CGFloat = 450

    var body: some View {
        // Re-read the slot from the live circle so the sheet updates after an action.
        let live = model.circles.circles.first { $0.id == circle.id } ?? circle
        let slot = live.khatmah.first { $0.juz == juz } ?? JuzSlot(juz: juz, memberID: nil, done: false)
        let me = model.circles.myID
        let owner = live.members.firstIndex { $0.id == slot.memberID }
        let pages = model.quran.pages(inJuz: juz)
        VStack(alignment: .leading, spacing: 14) {
            ScreenHeader(title: Copy.Reader.juz(juz), subtitle: Copy.Circle.pageRange(pages.lowerBound, pages.upperBound))
            HStack(spacing: 8) {
                if let owner {
                    let m = live.members[owner]
                    Avatar(name: m.name, kind: m.avatar.flatMap(AvatarKind.init(rawValue:)), size: 26, ring: nil)
                    Text(m.id == me ? Copy.Circle.yours : Copy.Circle.with(m.name)).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                } else {
                    Text(Copy.Circle.legendFree).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                }
                Spacer()
                // Done is a fact, said in words with iOS's bare check at the row's end: no palm pill
                // (CONSISTENCY.md: done and chosen wear no badge).
                if slot.done {
                    HStack(spacing: 5) {
                        NoteLine(text: Copy.Circle.legendRead, color: Palette.inkSoft)
                        ListCheck(kind: .done)
                    }
                }
            }
            if !live.code.isEmpty && !model.circles.sharesProgress(live.id) {
                Text(Copy.Circle.sharingPaused).font(Typo.small).foregroundStyle(Palette.inkSoft)
            } else if live.khatmahsCompleted != (openedRound ?? circle.khatmahsCompleted) {
                Text(Copy.Circle.completed).font(Typo.bodyBold).foregroundStyle(Palette.ink)
            } else if slot.memberID == me {
                if slot.done {
                    Button(Copy.Circle.undo) { model.circles.undoJuz(juz, in: live.id, quran: model.quran) }
                        .buttonStyle(SecondaryButtonStyle())
                } else {
                    // Three real buttons, strongest first: read it, say it's read, give it back.
                    Button(Copy.Circle.readJuz) {
                        read(model.prepareFamilyReading(juz: juz, in: live))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button(Copy.Circle.markJuzRead) { markPaper() }
                        .buttonStyle(SecondaryButtonStyle())
                        .confirmationDialog(Copy.Circle.finishRoundTitle, isPresented: $confirmingPaper,
                                            titleVisibility: .visible) {
                            Button(Copy.Circle.confirmPaper) { markPaper(confirmed: true) }
                            Button(Copy.Common.cancel, role: .cancel) {}
                        }
                    Button(Copy.Circle.release) { model.circles.releaseJuz(juz, in: live.id, round: shownRound) }
                        .buttonStyle(QuietButtonStyle())
                        .frame(maxWidth: .infinity)
                    Text(Copy.Circle.autoNote).font(Typo.small).foregroundStyle(Palette.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            } else if !slot.done {
                // A part someone holds names them and asks first; a free one is simply taken.
                let holder = owner.map { live.members[$0] }
                Button(Copy.Circle.take) {
                    if let holder { transferFrom = holder }
                    else { model.circles.takeJuz(juz, in: live.id, from: slot.memberID, round: shownRound) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .confirmationDialog(transferFrom.map { _ in Copy.Circle.transferTitle(juz) } ?? Copy.Circle.take,
                                    isPresented: Binding(get: { transferFrom != nil }, set: { if !$0 { transferFrom = nil } }),
                                    titleVisibility: .visible, presenting: transferFrom) { from in
                    // The round on screen when it was confirmed travels with it (r37 #2).
                    Button(Copy.Circle.transferConfirm) { model.circles.takeJuz(juz, in: live.id, from: from.id, round: shownRound) }
                    Button(Copy.Common.cancel, role: .cancel) {}
                } message: { from in
                    Text(Copy.Circle.transferHolder(from.name))
                }
                // inkSoft, not ink2: the sheet's face is the sky wash, where grey ink2 measured
                // about 3:1 on the afternoon's peach (autoNote above already uses it).
                // Only a part someone holds needs a word: a free one said «الجزء من نصيبك» before it was.
                if let holder {
                    Text(Copy.Circle.transferNote(holder.name))
                        .font(Typo.small).foregroundStyle(Palette.inkSoft)
                }
            }
        }
        .onAppear { if openedRound == nil { openedRound = circle.khatmahsCompleted } }
        .task {
            guard ScreenshotMode.screen == "juz-transfer" else { return }
            try? await Task.sleep(for: .milliseconds(1200))
            if let i = circle.members.firstIndex(where: { $0.id == circle.khatmah.first { $0.juz == juz }?.memberID }) {
                transferFrom = circle.members[i]
            }
        }
        .padding(22)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fitHeight = $0 }
        .scrollIfTooTall()
        // As tall as what it says (owner, 20 Dec 2026: a fixed 450 pt left a bland gap between the
        // part's facts and its buttons). No painting: it rises over the majlis already on screen.
        .presentationDetents([.height(min(max(fitHeight, 280), 640)), .large])
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// The round this sheet was opened in: a move confirmed here applies to that round only.
    private var shownRound: Int { openedRound ?? circle.khatmahsCompleted }

    private func markPaper(confirmed: Bool = false) {
        // A refresh while the dialog is open may have changed the owner or started another round.
        guard let live = model.circles.circles.first(where: { $0.id == circle.id }),
              live.khatmahsCompleted == (openedRound ?? circle.khatmahsCompleted),
              live.code.isEmpty || model.circles.sharesProgress(live.id),
              let slot = live.khatmah.first(where: { $0.juz == juz }),
              slot.memberID == model.circles.myID, !slot.done else { return }
        if !confirmed && live.juzDoneCount == Quran.juzCount - 1 {
            confirmingPaper = true
            return
        }
        model.circles.setJuzDone(juz, in: live.id, done: true)
        dismiss()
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

/// Choosing your picture. The chosen one stands on soft saffron frost, as a chosen OptionCard
/// does, its name in full ink and bold. It used to wear a saffron ring, the yellow outline the owner
/// rejected on every card and tile (18 Dec 2026). The others' names are softened ink, which holds
/// 4.5:1 on the sheet's wash (grey ink 2 measured 3.9:1).
/// The six painted faces as tiles, large: setup's «أيّ صورة تشبهك؟» and settings' «صورتك». The men over
/// the women, from the youngest to the eldest. The chosen tile fills, as a chosen option does.
struct FaceGrid: View {
    @Binding var selection: AvatarKind?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.shortStep) private var short
    /// iOS's Differentiate Without Colour: the chosen tile's fill is all that marks it.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour

    var body: some View {
        let rows: [[AvatarKind]] = typeSize.isAccessibilitySize
            ? [[.son, .daughter], [.baba, .mama], [.jadd, .jaddah]]
            : [[.son, .baba, .jadd], [.daughter, .mama, .jaddah]]
        VStack(spacing: 12) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(row) { tile($0) }
                }
            }
        }
        // Its own height: offered less by setup's page, the names shrank instead of the space around them.
        .fixedSize(horizontal: false, vertical: true)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tile(_ kind: AvatarKind) -> some View {
        let chosen = selection == kind
        return Button { selection = kind } label: {
            VStack(spacing: 10) {
                Avatar(name: kind.label, kind: kind, size: short ? 70 : 84, ring: nil)
                HStack(spacing: 4) {
                    if chosen && withoutColour { ListCheck(kind: .chosen, size: 14) }
                    Text(kind.label).font(Typo.display(18)).foregroundStyle(Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.top, short ? 10 : 14).padding(.bottom, short ? 4 : 8)
            .frame(maxWidth: .infinity)
            .frosted(radius: 26, tint: chosen ? Palette.saffronSoft.opacity(0.85) : nil)
            .animation(.easeOut(duration: 0.15), value: chosen)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .accessibilityLabel(kind.label)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// «صورتك», from settings: a tap changes it here and in every house.
struct FaceSheet: View {
    @Environment(AppModel.self) private var model
    @State private var height: CGFloat = 470

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(title: Copy.Settings.face, subtitle: Copy.Settings.faceHint)
                    .padding(.top, 22)
                FaceGrid(selection: Binding(get: { model.myFace }, set: { model.chooseFace($0) }))
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .plainPage()
        .presentationDetents([.height(height)])
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// The same faces in one small row, inside a form that has more to ask.
struct AvatarPicker: View {
    /// Nil until one is picked; pressing the chosen one again takes it back.
    @Binding var selection: AvatarKind?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Six names across broke mid-word at the largest text: there it is setup's grid.
        if typeSize.isAccessibilitySize {
            FaceGrid(selection: Binding(get: { selection }, set: { selection = $0 == selection ? nil : $0 }))
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 6) {
            ForEach(AvatarKind.allCases) { kind in
                let chosen = selection == kind
                Button { selection = chosen ? nil : kind } label: {
                    VStack(spacing: 4) {
                        Avatar(name: kind.label, kind: kind, size: 44, ring: nil)
                        Text(kind.label).font(chosen ? Typo.smallBold : Typo.small)
                            .foregroundStyle(chosen ? Palette.ink : Palette.inkSoft)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background {
                        if chosen {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Palette.saffronSoft.opacity(0.85))
                        }
                    }
                    .contentShape(Rectangle())
                    .animation(.easeOut(duration: 0.15), value: chosen)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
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
    @State private var avatar: AvatarKind?

    private var trimmedName: String { myName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: Copy.Circle.createTitle).padding(.bottom, 4)
                FormField(label: Copy.Circle.nameLabel) { FieldBox(placeholder: Copy.Circle.namePlaceholder, text: $name, label: Copy.Circle.nameLabel) }
                FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $myName, label: Copy.Circle.yourNameLabel) }
                if trimmedName.isEmpty { NameHint() }
                // Already picked in setup, it isn't asked again (settings change it).
                if model.myFace == nil {
                    FormField(label: Copy.Circle.avatarTitle) { AvatarPicker(selection: $avatar) }
                }
                FormField(label: Copy.Circle.dedicationLabel) { FieldBox(placeholder: Copy.Circle.dedicationPlaceholder, text: $dedication, label: Copy.Circle.dedicationLabel) }
                Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.inkSoft)
                Button(Copy.Circle.createButton) {
                    // The family sees this name. «أنت» is only ever the local label for oneself,
                    // so a blank name can't be sent as one (the button waits for a name).
                    let display = trimmedName
                    model.settings.displayName = display
                    model.circles.create(name: name.isEmpty ? Copy.Circle.defaultName : name,
                                         myName: display,
                                         avatar: avatar?.rawValue,
                                         dedication: dedication.isEmpty ? nil : dedication,
                                         premium: model.isPremium)
                    model.chooseFace(avatar)
                    model.circles.reportProgress(day: model.today, pages: model.pagesReadToday, target: model.state.pausedDays.contains(model.today) ? 0 : model.targetToday, streak: 0)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trimmedName.isEmpty)
                .padding(.top, 8)
            }
            .padding(24)
        }
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .onAppear {
            myName = model.settings.displayName
            avatar = model.myFace
        }
    }

}

/// Under an empty name field: why the main button waits, said once and quietly.
private struct NameHint: View {
    var body: some View {
        Text(Copy.Circle.yourNameHint).font(Typo.small).foregroundStyle(Palette.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, -6)
    }
}

/// A form field's name above it: it stays while you type, unlike a placeholder.
struct FormField<Field: View>: View {
    let label: String
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Softened ink: grey ink 2 measured 3.3–4.2:1 on the sheet's wash.
            Text(label).font(Typo.captionBold).foregroundStyle(Palette.inkSoft)
            field
        }
    }
}

/// The one text box: card fill, control edge, an example as the placeholder. `label` is the field's
/// spoken name (its caption above): the example alone told VoiceOver «مثلًا: …» with no purpose
/// (r39 #17).
struct FieldBox: View {
    let placeholder: String
    @Binding var text: String
    var label: String? = nil

    var body: some View {
        TextField(text: $text, prompt: Text(placeholder).foregroundStyle(Palette.placeholder)) { Text(label ?? placeholder) }
            .font(Typo.body)
            .padding(14)
            .frosted(radius: 18)
    }
}

struct JoinCircleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var pendingJoinCode: String?
    var onJoined: () -> Void = {}
    @State private var code = ""
    @State private var myName = ""
    @State private var avatar: AvatarKind?
    @State private var joining = false
    @State private var message: String?
    /// A pasted sentence with no code in it: say so instead of leaving the button silently off.
    @State private var unreadablePaste = false
    @State private var paywall = false

    private var trimmedName: String { myName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: Copy.Circle.joinButton).padding(.bottom, 4)
                FormField(label: Copy.Circle.codeLabel) {
                    TextField(text: Binding(
                        get: { Copy.Circle.formattedCode(code) },
                        set: { code = normalizedCode($0); unreadablePaste = InviteCode.isUnreadablePaste($0) }
                    ), prompt: Text(Copy.Circle.codePlaceholder).font(Typo.body).foregroundStyle(Palette.placeholder)) { Text(Copy.Circle.codeLabel) }
                        // Text styles (footnote 13, title2 22) so the code scales with Dynamic Type.
                        .font(.system(.title2, design: .monospaced, weight: .bold))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.center)
                        .padding(14)
                        .frosted(radius: 18)
                        .environment(\.layoutDirection, .leftToRight)
                }
                if unreadablePaste { Text(Copy.Circle.codeUnreadable).font(Typo.captionBold).foregroundStyle(Palette.ink) }
                FormField(label: Copy.Circle.yourNameLabel) { FieldBox(placeholder: Copy.Circle.yourName, text: $myName, label: Copy.Circle.yourNameLabel) }
                if trimmedName.isEmpty { NameHint() }
                // Already picked in setup, it isn't asked again (settings change it).
                if model.myFace == nil {
                    FormField(label: Copy.Circle.avatarTitle) { AvatarPicker(selection: $avatar) }
                }
                Text(Copy.Circle.privacy).font(Typo.small).foregroundStyle(Palette.inkSoft)
                // A sentence is ink (GLASS.md): red measured 2.1–2.8:1 on the sheet's wash.
                if let message { Text(message).font(Typo.captionBold).foregroundStyle(Palette.ink) }
                Button {
                    // A new house past the plan's limit: Free offers Plus; Plus at ten says so.
                    if model.circles.house(withCode: code) == nil && !model.circles.canAddHouse(premium: model.isPremium) {
                        if model.isPremium {
                            message = Copy.Circle.houseLimit
                            VoiceOver.say(message)
                        } else {
                            paywall = true
                        }
                        return
                    }
                    joining = true
                    Task {
                        // The family sees this name; «أنت» stays the local label for oneself.
                        let name = trimmedName
                        let ok = await model.circles.join(code: code, myName: name, avatar: avatar?.rawValue, premium: model.isPremium)
                        joining = false
                        if ok {
                            model.settings.displayName = name
                            model.chooseFace(avatar)
                            model.circles.reportProgress(day: model.today, pages: model.pagesReadToday,
                                                         target: model.state.pausedDays.contains(model.today) ? 0 : model.targetToday, streak: 0)
                            onJoined()
                            dismiss()
                        } else {
                            message = model.circles.lastError
                            // Each time: the same code tried again fails with the same words.
                            VoiceOver.say(message)
                        }
                    }
                } label: {
                    if joining { ProgressView().tint(Palette.onAccent) } else { Text(Copy.Circle.joinAction) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!InviteCode.isValid(code) || trimmedName.isEmpty)
                .padding(.top, 6)
            }
            .padding(24)
            .disabled(joining)
        }
        .speaks(unreadablePaste ? Copy.Circle.codeUnreadable : nil)
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.large])
        .interactiveDismissDisabled(joining)
        .sheet(isPresented: $paywall) { PaywallView().plusSheet() }
        .onChange(of: pendingJoinCode, initial: true) { _, incoming in
            guard let incoming else { return }
            code = normalizedCode(incoming)
            pendingJoinCode = nil
            message = nil
        }
        .onAppear {
            myName = model.settings.displayName
            avatar = model.myFace
        }
    }

    /// The bare code, its link or the whole WhatsApp invitation all give the same eight characters.
    private func normalizedCode(_ input: String) -> String { InviteCode.extract(from: input) }
}

/// What «بيوتي» asks the family tab to do once house settings close.
enum HouseChoice: Equatable {
    case house(String), create, join
}

struct HouseSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let circleID: String
    var choose: (HouseChoice) -> Void = { _ in }
    @State private var paywall = false
    @State private var leaving = false
    @State private var rotating = false
    @State private var removing: CircleMember?
    @State private var busy = false

    var body: some View {
        let circle = model.circles.circles.first { $0.id == circleID }
        let owner = circle?.ownerID == model.circles.myID
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Circle.settings, subtitle: circle?.name)
                if circle != nil { houses }
                if let circle {
                    // Rows in cards, like Settings (deleting your data is a row there too), not
                    // a lone full-width button on an empty sheet.
                    if owner {
                        GroupCard {
                            ActionRow(symbol: "arrow.triangle.2.circlepath", title: Copy.Circle.rotateCode) { rotating = true }
                        }
                        let others = circle.members.filter { $0.id != model.circles.myID }
                        if !others.isEmpty {
                            GroupCard {
                                ForEach(others) { member in
                                    ListRow(title: member.name) {
                                        Avatar(name: member.name, kind: member.avatar.flatMap(AvatarKind.init(rawValue:)), size: 36, ring: nil)
                                    } trailing: {
                                        // Red words: it removes someone (and asks first).
                                        Button(Copy.Circle.remove, role: .destructive) { removing = member }
                                            .buttonStyle(QuietButtonStyle(color: Palette.redInk))
                                            .accessibilityLabel(Copy.Circle.removeNamed(member.name))
                                    }
                                }
                            }
                        }
                    }
                    GroupCard {
                        ActionRow(symbol: "rectangle.portrait.and.arrow.right", title: Copy.Circle.leave,
                                  role: .destructive) { leaving = true }
                    }
                }
                if let error = model.circles.lastError { Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft) }
            }
            .padding(24)
            .disabled(busy)
        }
        // The house from outside: at half height the family tab's majlis shows above the sheet, and
        // the same painting twice read as a mistake.
        .plainPage()
        .environment(\.layoutDirection, .rightToLeft)
        // Half height: «بيوتي» comes first, then this house's own rows.
        .presentationDetents(ScreenshotMode.screen?.hasPrefix("circle-houses") == true ? [.large] : [.medium, .large])
        .sheet(isPresented: $paywall) { PaywallView().plusSheet() }
        .confirmationDialog(Copy.Circle.leaveConfirm, isPresented: $leaving, titleVisibility: .visible) {
            Button(Copy.Circle.leave, role: .destructive) {
                if model.circles.leave(circleID) { dismiss() }
            }
        } message: { Text(Copy.Circle.leaveBody) }
        .confirmationDialog(Copy.Circle.rotateCode, isPresented: $rotating, titleVisibility: .visible) {
            Button(Copy.Circle.rotateCode) { perform { await model.circles.rotateCode(circleID) } }
        } message: { Text(Copy.Circle.rotateBody) }
        .confirmationDialog(removing.map { Copy.Circle.removeConfirm($0.name) } ?? Copy.Circle.remove,
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            if let member = removing {
                Button(Copy.Circle.remove, role: .destructive) { perform { await model.circles.removeMember(member.id, from: circleID) } }
            }
        } message: { Text(Copy.Circle.removeBody) }
    }

    private func perform(_ work: @escaping @MainActor () async -> Void) {
        busy = true
        Task { await work(); busy = false }
    }

    /// «بيوتي»: every house this phone is in (the one on screen checked), then making another or
    /// joining one with a code. Free has one house, so a second opens Plus; Plus stops at ten.
    private var houses: some View {
        let premium = model.isPremium
        let canAdd = model.circles.canAddHouse(premium: premium)
        let note: String? = canAdd ? nil : (premium ? Copy.Circle.housesFull : Copy.Circle.housesFree)
        return GroupCard(title: Copy.Circle.houses, subtitle: note) {
            if model.circles.circles.count > 1 {
                ForEach(model.circles.circles) { house in
                    let shown = house.id == circleID
                    Button { choose(.house(house.id)) } label: {
                        // A plain list of names with iOS's check on the one shown, as a picker.
                        ListRow(title: house.name) {
                            EmptyView()
                        } trailing: {
                            if shown { ListCheck(kind: .chosen) }
                        }
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(FlatPressStyle())
                    .disabled(shown)
                    .accessibilityValue(shown ? Copy.Circle.shownHouse : "")
                    .accessibilityAddTraits(shown ? .isSelected : [])
                    DashedDivider()
                }
            }
            addRow(symbol: "house", title: Copy.Circle.newHouse, canAdd: canAdd, premium: premium) { choose(.create) }
            DashedDivider()
            // «عندي رمز» always opens code entry: a code for a house you're already in is no new
            // house. The join sheet applies the limit once it knows (r37 #12).
            addRow(symbol: "key", title: Copy.Circle.joinButton, canAdd: true, premium: premium) { choose(.join) }
        }
    }

    /// A way to another house. Free at its one house: the row opens Plus. Plus at ten: faded.
    private func addRow(symbol: String, title: String, canAdd: Bool, premium: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if canAdd { action() } else if !premium { paywall = true }
        } label: {
            ListRow(symbol: symbol, title: title) { Chevron() }
        }
        .buttonStyle(FlatPressStyle())
        .disabled(!canAdd && premium)
        .opacity(!canAdd && premium ? 0.45 : 1)
    }
}
