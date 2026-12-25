import StoreKit
import SwiftUI
import WirdCore

struct HomeView: View {
    @Environment(AppModel.self) private var model
    var showReader: () -> Void
    var openSettings: () -> Void
    var openFamily: () -> Void
    @Environment(\.timeZone) private var deviceZone
    @State private var showLastTen = false
    @State private var showRecord = false
    @State private var showPause = false
    @State private var unseenReading = false
    @Environment(\.requestReview) private var requestReview
    @AppStorage("askedForRating") private var askedForRating = false
    @State private var mayAskForRating = false
    @State private var dayCardHeight: CGFloat?
    @State private var catchUpHeight: CGFloat?
    @State private var lostHeight: CGFloat?
    @State private var actionHeight: CGFloat = 56
    @State private var headerHeight: CGFloat = 46
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Sheets grow out of the control that opens them (GLASS.md).
    @Namespace private var zoom


    var body: some View {
        let moment = model.skyMoment
        let phase = moment.phase
        NavigationStack {
            GeometryReader { geo in
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            // The house in the light of the real hour, edge to edge behind the status bar
                            // and the date. It blends through the five prayer frames as the day goes on.
                            ZStack(alignment: .top) {
                                let band = heroHeight(geo)
                                HouseScene(moment: moment,
                                           doorOpen: model.doorOpen, lights: model.litWindows)
                                    .frame(height: geo.safeAreaInsets.top + band)
                                header(dark: moment.dominant.isDark)
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                                    .nearest(rest: geo.safeAreaInsets.top + 6, lag: reduceMotion ? 0 : Depth.lag)
                                    .padding(.top, geo.safeAreaInsets.top + 6)
                                    .padding(.horizontal, Metrics.gutter)
                            }
                            VStack(spacing: 16) {
                                // A run that went out comes first, until reading lights a new one: under the
                                // day it was half behind the main button on a short phone.
                                if let lost = model.runLost {
                                    LostRunCard(days: lost, read: openReader)
                                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lostHeight = $0 }
                                }
                                DayCard(openReader: openReader, openLastTen: { showLastTen = true }, zoom: zoom)
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured($dayCardHeight, $0) }
                                if model.saveFailed {
                                    NoteLine(text: Copy.Home.notSaved, size: 14, align: .leading, color: Palette.ink.opacity(0.8))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                if model.settings.effectiveLocation.needsRefresh(in: deviceZone) {
                                    Button(Copy.Settings.locationChanged, action: openSettings)
                                        .buttonStyle(SecondaryButtonStyle())
                                }
                                // Behind on the khatmah: a note under the day card (the button
                                // floats above the tab bar, the same place every day).
                                // The week's delay can catch the plan up: its undo stays for a few seconds.
                                let catchUp = model.isWirdDone ? nil : model.catchUp
                                if catchUp != nil || model.finishMovedAt != nil {
                                    CatchUpNote(info: catchUp)
                                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured($catchUpHeight, $0) }
                                }
                                // Today's pages are only part of the story. Show how the whole khatmah
                                // is going, and the family when there's someone to read with: in a
                                // house of one the only face would be your own, which the day card
                                // already shows (inviting lives on the Family tab).
                                HomeKhatmahCard(showReader: showReader)
                                if let circle = model.circles.primary, circle.members.count > 1 {
                                    // Opens the house this card shows, whichever the family tab last showed.
                                    HomeFamilyCard(circle: circle, myID: model.circles.myID,
                                                   openFamily: { model.circles.select(circle.id); openFamily() })
                                        .id("home-more")
                                }
                                switch model.season {
                                case .eid, .shawwal: ShawwalCard().padding(.top, 12).id("shawwal-more")
                                default: EmptyView()
                                }
                            }
                            // Words that change while the cards move change at once: a new plan's numbers and days
                            // faded through the old ones, line by line.
                            .contentTransition(.identity)
                            .padding(.top, -HouseScene.overlap)
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.bottom, 24)
                        }
                        .pullsNoFurther()
                    }
                    .ignoresSafeArea(edges: .top)
                    .scrollIndicators(.hidden)
                    .statusBarScrim(ScreenTop(painting: .house, moment: moment, foot: (geo.safeAreaInsets.top + heroHeight(geo)) * HouseScene.foot,
                                               lag: reduceMotion ? 0 : Depth.lag))
                    .tabBarScrim()
                    .floatingAction {
                        mainAction
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { actionHeight = $0 }
                            .padding(.horizontal, Metrics.gutter).padding(.bottom, 14)
                    }
                    .task {
                        // Let the floating action take its space before framing the last card.
                        // "shawwal-more" frames the fasts card, which starts below the first screen.
                        guard let screen = ScreenshotMode.screen, screen.hasPrefix("home-more") || screen.hasPrefix("home-end") || ["shawwal-more", "shawwal-done", "preramadan-gap"].contains(screen) else { return }
                        try? await Task.sleep(for: .milliseconds(350))
                        let target = screen.hasPrefix("shawwal") ? "shawwal-more" : "home-more"
                        // "home-end": as far down as the page goes, the painting gone by.
                        if !Task.isCancelled { proxy.scrollTo(target, anchor: screen.hasPrefix("home-end") ? .top : .bottom) }
                    }
                }
            }
            .paintedPage()
            // The ground's light swells when a prayer is ticked or a page is read; pages read in the
            // mushaf show it on the way back here.
            .onChange(of: model.prayersPrayed.count) { old, new in if new > old { GroundGlow.shared.swell() } }
            .onChange(of: model.pagesReadToday) { old, new in if new > old { unseenReading = true } }
            .onAppear {
                guard unseenReading else { return }
                unseenReading = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { GroundGlow.shared.swell() }
                // A rating is asked for once the habit is real (the third day read in full), back here with the
                // door open; never on install, nor over the mushaf.
                if model.isWirdDone, !askedForRating, ScreenshotMode.screen == nil,
                   model.state.days.values.filter(\.isComplete).count >= 3 { mayAskForRating = true }
            }
            .onDisappear { mayAskForRating = false }
            .task(id: mayAskForRating) {
                guard mayAskForRating else { return }
                try? await Task.sleep(for: .seconds(2))
                // Gone elsewhere meanwhile, or something is open over Home: another day.
                guard !Task.isCancelled, !showPause, !showRecord, !showLastTen else { return }
                askedForRating = true
                requestReview()
            }
            .toolbar(.hidden, for: .navigationBar)
            .speaks(model.saveFailed ? Copy.Home.notSaved : nil)
            // Always night, its handle and the bubble its clock opens included: by day those kept the day's light.
            .sheet(isPresented: $showLastTen) {
                LastTenView().paperSheet(Palette.night).preferredColorScheme(.dark).zooms(from: "lastten", in: zoom)
            }
            .sheet(isPresented: $showRecord) { RecordView(height: RecordView.fitting(model)).paperSheet().zooms(from: "record", in: zoom) }
            .fullScreenCover(isPresented: $showPause) { PrayerPauseFlow().zooms(from: "pause", in: zoom) }
            .task { if ScreenshotMode.screen == "motion" { await playMotionDemo() } }
            .task {
                // Screenshot mode opens these once the first layout has settled: asked for while
                // Home was still measuring its cards, a sheet was sometimes dropped (r56, r57).
                guard let screen = ScreenshotMode.screen,
                      ["lastten", "record", "pause", "year"].contains(where: { screen.hasPrefix($0) }) else { return }
                try? await Task.sleep(for: .milliseconds(1800))
                guard !Task.isCancelled else { return }
                if screen.hasPrefix("lastten") { showLastTen = true }
                if screen.hasPrefix("record") || screen.hasPrefix("year") { showRecord = true }
                if screen.hasPrefix("pause") { showPause = true }
            }
        }
        // After Maghrib (and at dawn) the whole Today screen turns to its night theme, under the `Dissolve` of whoever
        // turns it. (With a movement of its own here, every word that changed at that minute took over a second to fade
        // through the one before it.)
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
    }

    /// The house gives way as a card under it grows, and comes back as it shrinks: with the card. Set at once, as it was
    /// measured, it moved every card in one frame, in the middle of their own movement.
    private func measured(_ height: Binding<CGFloat?>, _ now: CGFloat) {
        guard let before = height.wrappedValue else { height.wrappedValue = now; return }
        let moves = Animation.spring(response: 0.4)
        withAnimation(now < before ? moves.onceGone : moves) { height.wrappedValue = now }
    }

    private func openReader() {
        model.openReaderAtBookmark()
        showReader()
    }

    /// The day's main action, floating above the tab bar (GLASS.md).
    /// One button whatever the hour asks for, so only its words change.
    private var mainAction: some View {
        let action = model.homeAction
        return Button {
            switch action {
            case .read: openReader()
            case .lightWird: withAnimation(.spring(response: 0.4)) { model.startLightWird() }
            case .confirm, .pauseRunning, .pause: showPause = true
            }
        } label: {
            words(for: action).takesTurns(action)
        }
        .buttonStyle(PrimaryButtonStyle())
        .zoomSource("pause", in: zoom)
        .accessibilityHint(action == .read ? Copy.Home.pagesLeft(model.pagesLeftToday) : "")
        .settlesFirst(action)       // a second quick press fell on what the first had made of it
    }

    /// Words only: the old hands glyph read as clapping. The hourglass stays while a pause runs.
    @ViewBuilder private func words(for action: HomeAction) -> some View {
        switch action {
        case .confirm(let slot): Label(Copy.Pause.confirm(slot), systemImage: "checkmark")
        case .pauseRunning: Label(Copy.Pause.running, systemImage: "hourglass")
        case .pause(let slot): Text(Copy.Pause.button(slot))
        case .lightWird: Text(Copy.Home.lightWird)
        case .read: Text(Copy.Reader.keepReading)
        }
    }

    /// "-screenshot motion" (CI records it as video): the pause grows out of the main button and
    /// shrinks back into it; then the day is read in thirds, so the windows light right to
    /// left, and with the last fifth the door opens.
    private func playMotionDemo() async {
        // Slow enough that CI's frame burst (a frame every ~2 s) catches every state.
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        await wait(2.0)
        showPause = true
        await wait(3.5)
        showPause = false
        await wait(2.5)
        var page = 400                                      // unread in the demo (it has read ~260)
        let target = model.targetToday
        for k in 1...DayRecord.windows {
            let goal = Int((Double(target) * Double(k) / Double(DayRecord.windows)).rounded(.up))
            withAnimation(.easeInOut(duration: 0.8)) {
                while model.pagesReadToday < goal { model.markRead(page: page); page += 1 }
            }
            await wait(2.6)
        }
    }

    /// The house fills the room the day card and the floating action leave, a little more than
    /// before (the button left the page). Capped so the square painting never loses much of its
    /// sides (it fills by its longer side), and never shorter than it used to be.
    private func heroHeight(_ geo: GeometryProxy) -> CGFloat {
        let moon = model.eidMoonLength != nil
        let seasonLine = DayCard.hasSeasonLine(model.season, awaitsEidMoon: moon, ramadanLeftover: model.ramadanLeftover != nil)
        let base = HouseScene.height(width: geo.size.width) - (seasonLine ? HouseScene.seasonLineRoom : 0)
        // Only the first layout needs an estimate. The pill takes at least 44 pt plus the
        // stack's 14 pt gap. All three measured heights depend on width, never on the hero.
        let seasonEstimate: CGFloat = (model.season.isLastTenNights ? 58 : (seasonLine && !moon ? 46 : 0))
            + (moon ? 84 : 0)
        let card = dayCardHeight ?? (255 + seasonEstimate)
        let bar = actionHeight + 28
        // Keep the shorter band on catch-up days.
        // The few seconds of «أُجّلت الختمة أسبوعًا» count too: its undo sat under the action.
        // A run that went out as well: the news stands whole above the button, not half behind it.
        let lost = model.runLost != nil
        let behind = lost || !model.isWirdDone && (model.catchUp != nil || model.finishMovedAt != nil)
        // Eid and Shawwal keep the usual band. Their fasts card now comes after the khatmah and
        // family cards, so it can't start in view, and shrinking the house for it (190 pt, down to
        // the floor) only lifted the family card, a button, under the floating action. In r51,
        // before those cards, it was the fasts card's own button that sat under it. At the usual
        // height the khatmah card's title peeks above the main button, and the rest of that card,
        // which isn't a button, lies under it (iPhone 16 Pro: the card at 639 to 755 pt, the button
        // at 721 to 777).
        let extra: CGFloat = lost ? (lostHeight ?? 78) + 16 : behind ? (catchUpHeight ?? 102) + 16 : 0
        // The note that a save failed stands between the day card and these: two lines and a gap.
        let unsaved: CGFloat = model.saveFailed ? 56 : 0
        // Leave the next title in sight so it's clear there's more to scroll to. Keep the
        // house's usual minimum height even when the title won't fit on a short phone. 44, not
        // 56: at 56 the khatmah card's green bar sat level with the button's top, and its end
        // showed past the capsule's round corner like a glitch (r41 #15); 12 pt lower it lies
        // where the capsule is full width, and the title row still clears it.
        let peek: CGFloat = 44
        let fill = geo.size.height - bar - card - max(extra + unsaved, peek) + HouseScene.overlap
        // The square painting fills the band by its height, so a taller band crops its sides; at
        // 1.06 × width all three windows (x 4%–98% of the painting) stay in view to light.
        let cap = geo.size.width * 1.06 - geo.safeAreaInsets.top
        let minimum = geo.size.width * 0.62
        let growth = max(0, card - 255 - (seasonLine ? 46 : 0)) + max(0, actionHeight - 56)
        // On a short phone (an SE is 667 pt) the house's usual height pushed the day card's
        // reading row under the floating action (r59). The house gives way first, down to
        // `minimum`, so the whole day card stays above the action even with no title peeking.
        let fitsCard = geo.size.height - bar - card + HouseScene.overlap
        let floor = behind ? minimum : max(minimum, min(base - growth, fitsCard))
        // At the largest text the date takes two lines, and over the short band it lay on the towers.
        // Their tops are 52% of the painting above its foot: the sky grows until the date clears them
        // (the page scrolls at these sizes anyway).
        let clear = typeSize.isAccessibilitySize ? headerHeight + 6 + 12 + geo.size.width * 0.52 : 0
        return max(floor, clear, min(fill, cap))
    }

    /// The date over the sky, with the streak and settings. Its ink follows the sky behind it.
    private func header(dark: Bool) -> some View {
        let date = ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.civilToday.startDate(in: model.timeZone), tz: model.timeZone)
        // At large text the one line shrank back to almost its default size (r32): it breaks
        // after the weekday instead, and only shrinks if even two lines don't fit.
        let stacked = date.range(of: " ").map { date.replacingCharacters(in: $0, with: "\n") } ?? date
        return HStack(alignment: .center) {
            ViewThatFits(in: .horizontal) {
                dateTitle(date, dark: dark).lineLimit(1).fixedSize()
                dateTitle(stacked, dark: dark).lineLimit(2).minimumScaleFactor(0.5)
            }
            Spacer()
            // The streak and settings float on glass over the sky, as one group (GLASS.md).
            GlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    StreakTile(days: model.streak, fading: model.runAtRisk != nil) { showRecord = true }
                        .zoomSource("record", in: zoom)
                    GlassIconButton(symbol: "gearshape.fill", label: Copy.Settings.title, action: openSettings)
                }
            }
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }

    private func dateTitle(_ text: String, dark: Bool) -> some View {
        Text(text)
            .font(Typo.display(24))
            .foregroundStyle(Palette.ink)
            .shadow(color: (dark ? Color.black : Color.white).opacity(0.35), radius: 6)
            .accessibilityAddTraits(.isHeader)
    }
}

extension AppModel {
    var homeAction: HomeAction {
        HomeAction.next(state: state, today: today, record: todayRecord, current: currentPrayer, prayed: prayersPrayed,
                        active: settings.activePause, pending: settings.pendingPause,
                        pauseLeads: FeatureFlags.lock && lock.canPausePrayer)
    }
}
