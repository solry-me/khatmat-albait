import SwiftUI
import WirdCore

struct CircleView: View {
    @Environment(AppModel.self) private var model
    @Binding var pendingJoinCode: String?
    var openReaderAt: (Int) -> Void = { _ in }
    @State private var creating = false
    @State private var joining = false
    /// On screen: a sync can fail while another tab is open.
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The id the house on the page was first shown under.
    @State private var shownID = ""
    /// The empty house's title, and all that is under its painting.
    @State private var titleHeight: CGFloat = 0
    @State private var waysHeight: CGFloat = 0

    var body: some View {
        let phase = model.skyPhase
        let moment = model.skyMoment
        NavigationStack {
            Group {
                // The house chosen in «بيوتي», or opened from Home or the reader.
                if let circle = model.circles.current {
                    CircleDetail(circle: circle, moment: moment, openReaderAt: openReaderAt,
                                 startCreate: { creating = true }, startJoin: { joining = true })
                        .id(identity(of: circle))
                        .onChange(of: circle.id, initial: true) { shownID = identity(of: circle) }
                } else {
                    emptyState(moment: moment)
                }
            }
            .paintedPage(.majlis, at: moment)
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
                noticeSeen()
            }
            .onChange(of: joining || creating) { _, _ in noticeSeen() }
            .onDisappear { shown = false }
            .onAppear {
                shown = true
                noticeSeen()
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
                    noticeSeen()
                    // Longer while the server keeps failing, and back to normal as soon as any sync works.
                    repeat {
                        try? await Task.sleep(for: .seconds(10))
                    } while !Task.isCancelled && !model.circles.lookIsDue
                }
            }
        }
        // Like Today, the house follows the hour: after Maghrib its page turns to the night theme.
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
    }

    /// One page for each house, and the same one when the server gives a house made here its real id: it was made anew
    /// then, and whatever had been opened over it closed by itself.
    private func identity(of circle: ReadingCircle) -> String {
        model.circles.resolvedID(shownID) == circle.id ? shownID : circle.id
    }

    /// What the houses had to say is on the page, and nothing lies over it: under the form for joining another house, the
    /// news of being removed from one was taken for read.
    private func noticeSeen() {
        if shown && !joining && !creating { model.circles.noticeSeen() }
    }

    /// No house yet: the majlis in the light of the hour, its cushions waiting, the title on its
    /// wall; then what a family house is and the two ways in.
    private func emptyState(moment: SkyMoment) -> some View {
        GeometryReader { geo in
            let room = MajlisScene.height(width: geo.size.width, title: geo.safeAreaInsets.top + 10 + titleHeight,
                                          room: geo.size.height + geo.safeAreaInsets.top - waysHeight)
            let short = geo.size.height < 620
            ScrollView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        MajlisScene(moment: moment)
                            .frame(height: room)
                        Text(Copy.Circle.emptyTitle)
                            .font(Typo.screenTitle).foregroundStyle(Palette.ink)
                            .accessibilityAddTraits(.isHeader)
                            .shadow(color: (moment.dominant.isDark ? Color.black : Color.white).opacity(0.35), radius: 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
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
                            .padding(.top, short ? 14 : 20)
                        Button(Copy.Circle.joinButton) { joining = true }
                            .buttonStyle(SecondaryButtonStyle())
                            .padding(.top, short ? 8 : 12)
                        Text(Copy.Circle.privacy)
                            .font(Typo.small).foregroundStyle(Palette.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(.top, short ? 10 : 14).padding(.horizontal, 20)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    // On a short phone the words come up onto the floor under the rug, or their last line fades behind the tab bar.
                    .padding(.top, short ? -26 : 4)
                    .padding(.bottom, 24)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { waysHeight = $0 }
                }
                .pullsNoFurther()
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .statusBarScrim(ScreenTop(painting: .majlis, moment: moment, foot: MajlisScene.foot(height: room),
                                       lag: Depth.lag(reduceMotion)))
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

/// The family's house: its majlis at the top (the cushions round the mushaf, in Home's hour) with the family's name on
/// its wall, the shared khatmah and the family today. The faces come first when space is tight, inviting as the last
/// face. Who holds which juz, the code and the card are one tap away in the details. The big button for your next juz
/// floats above the tab bar, as Home's main button does.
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
    /// The same, down to the foot of whichever card comes first.
    @State private var heightThroughFirst: CGFloat = 0
    @State private var actionHeight: CGFloat = 0
    /// The house's name, while it stands on the wall in one line.
    @State private var nameHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// What a line about the connection takes while it stands: it comes and goes by itself, and must not change the
    /// order of the cards.
    @State private var errorRoom: CGFloat = 0

    var body: some View {
        let myID = model.circles.myID
        let next = model.circles.nextJuz(in: circle)
        let help = circle.helpPart(for: myID)
        let inviteText: String? = circle.code.isEmpty ? nil
            : Copy.Circle.inviteMessage(code: circle.code, link: model.circles.inviteURL(for: circle).absoluteString)
        // A house of one: inviting is what it needs, so that is its big button, and reading a part
        // the quieter one. It offered all thirty parts to one person, the invitation a small seat.
        let alone = circle.members.count == 1 && inviteText != nil
        let finished = circle.hasJustFinished(for: myID)
        let family = Group {
            if alone {
                AloneCard(next: next) { selected = $0 }
            } else if circle.members.count == 1 {
                // No code yet, so nothing to invite with: made offline, the house stood there with no word of why.
                AloneCard(next: nil, title: Copy.Circle.waitingTitle, line: Copy.Circle.waitingBody) { selected = $0 }
            } else {
                FamilyToday(circle: circle, myID: myID, inviteText: inviteText, openDetails: { detailsOpen = true })
            }
        }
        GeometryReader { geo in
            let room = MajlisScene.height(width: geo.size.width, title: geo.safeAreaInsets.top + 6 + nameHeight)
            // The majlis extends behind the status bar. The action (including its bottom gap)
            // takes room only while there's a juz to read.
            let available = geo.size.height + geo.safeAreaInsets.top - (next == nil && !alone && !finished ? 0 : actionHeight)
            let tight = heightThroughCards - errorRoom > available
            // Not over a khatmah just finished: on an SE nothing in sight said what the big button would send.
            let familyFirst = tight && !finished
            // A next card that would show no more than its edge over the floating button waits below it (a white
            // sliver on an SE). Showing its title, it says there is more.
            let peek = available - heightThroughFirst - Metrics.cardGap
            let wait = tight && peek > 0 && peek < 48 ? peek + 8 : 0
            ScrollView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        MajlisScene(moment: moment)
                            .frame(height: room)
                        if !moment.dominant.isDark {
                            // By day a soft light falls from the top behind the title, whose dark ink crosses a dark
                            // ceiling beam (2.2:1 without it). Gone before the window.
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
                            .nearest(rest: geo.safeAreaInsets.top + 6, lag: Depth.lag(reduceMotion))
                            .padding(.top, geo.safeAreaInsets.top + 6)
                            .padding(.horizontal, Metrics.gutter)
                    }
                    VStack(spacing: Metrics.cardGap) {
                        PendingLeave()
                        if !model.circles.countsReading(in: circle) {
                            Text(Copy.Circle.sharingPaused).font(Typo.small).foregroundStyle(Palette.inkSoft)
                            Button(Copy.Circle.enableSharing) { model.circles.enableSharing(circle.id) }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                        if familyFirst {
                            family
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("house")).maxY } action: { heightThroughFirst = $0 }
                                .padding(.bottom, wait)
                        }
                        KhatmahCard(circle: circle, myID: myID, begin: next.map { part in { selected = part } }, shares: alone)
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("house")).maxY } action: { if !familyFirst { heightThroughFirst = $0 } }
                            .padding(.bottom, familyFirst ? 0 : wait)
                        // Your next juz is the floating button (below); with yours all read, the
                        // offer to help sits here as a card.
                        if next == nil, let help, circle.juzDoneCount < 30 {
                            HelpRow { selected = help }
                        }
                        if let error = model.circles.lastError {
                            Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { errorRoom = $0 + Metrics.cardGap }
                        }
                        if !familyFirst { family }
                    }
                    .padding(.top, -HouseScene.overlap)
                    .padding(.horizontal, Metrics.gutter)
                }
                .coordinateSpace(.named("house"))
                // This height includes any notices and offer to help, and is independent of card order.
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heightThroughCards = $0 }
                Color.clear.frame(height: 24).accessibilityHidden(true).pullsNoFurther()
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .statusBarScrim(ScreenTop(painting: .majlis, moment: moment, foot: MajlisScene.foot(height: room),
                                       lag: Depth.lag(reduceMotion)))
            .tabBarScrim()
            // Your next juz floats above the tab bar, where Home's main button is.
            .floatingAction {
                Group {
                    if alone, let inviteText {
                        ShareLink(item: inviteText) { Label(Copy.Circle.invite, systemImage: "person.badge.plus") }
                            .buttonStyle(PrimaryButtonStyle())
                            .simultaneousGesture(TapGesture().onEnded { Analytics.track(.inviteShared) })
                    } else if finished {
                        // Finished together: the news comes first, and the next khatmah is the card's small button. (The big
                        // one began all over again, and thirty parts read by five people ended in one line of small text.)
                        KhatmahShareButton(title: circle.name, line: Copy.Circle.cardFamilyLine, people: circle.finishers, at: circle.finishedAt)
                            .buttonStyle(PrimaryButtonStyle())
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
        .onChange(of: model.circles.lastError == nil) { _, gone in if gone { errorRoom = 0 } }
        .sensoryFeedback(.success, trigger: circle.juzDoneCount)
        .onChange(of: circle.juzDoneCount) { old, new in if new > old { GroundGlow.shared.swell() } }
        .sheet(isPresented: $settingsOpen, onDismiss: {
            guard let choice = houseChoice else { return }
            houseChoice = nil
            switch choice {
            case .house(let id): model.circles.select(id)
            case .create: startCreate()
            case .join: startJoin()
            case .leave: _ = model.circles.leave(circle.id)      // what goes wrong is said on this page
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
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { nameHeight = $0 }
            // The gear stands over the name here, and is still read after it.
            VStack(alignment: .trailing, spacing: 8) {
                settings.accessibilitySortPriority(-1)
                // The long title may run beyond the wall. Give it the shared card face
                // and leave clearance for the first card overlapping the painting.
                title.fixedSize(horizontal: false, vertical: true)
                    .panel()
            }
            .padding(.bottom, HouseScene.overlap + 12)
            .accessibilityElement(children: .contain)
            .onAppear { nameHeight = 0 }
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }
}

/// A house with no one in it yet but its owner: what happens when the family comes, and the part
/// that can be read meanwhile.
private struct AloneCard: View {
    let next: JuzSlot?
    var title = Copy.Circle.aloneTitle
    var line = Copy.Circle.aloneBody
    var read: (JuzSlot) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                NoteLine(text: line, size: 14, align: .leading)
            }
            if let next {
                Button(Copy.Circle.readJuzN(next.juz)) { read(next) }
                    .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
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
                .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: !large))
                .frame(width: large ? nil : 96)
        }
        .panel()
    }
}
