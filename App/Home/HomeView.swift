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
    /// Sheets grow out of the control that opens them (GLASS.md).
    @Namespace private var zoom

    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let moment = model.skyMoment(system: systemScheme)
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
                                HouseScene(moment: Self.sky(moment, band: typeSize.isAccessibilitySize ? 0 : band, width: geo.size.width),
                                           doorOpen: model.isWirdDone, lights: model.litVents)
                                    .frame(height: geo.safeAreaInsets.top + band)
                                header(dark: moment.dominant.isDark)
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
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
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dayCardHeight = $0 }
                                if model.saveFailed {
                                    NoteLine(text: Copy.Home.notSaved, size: 14, align: .leading, color: Palette.ink.opacity(0.8))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                if model.settings.effectiveLocation.needsRefresh(in: deviceZone) {
                                    Button(Copy.Settings.locationChanged, action: openSettings)
                                        .buttonStyle(SecondaryButtonStyle())
                                }
                                // Behind on the khatmah: a dashed note under the day card (the button
                                // floats above the tab bar, the same place every day).
                                if !model.isWirdDone, let catchUp = model.catchUp {
                                    CatchUpNote(info: catchUp)
                                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { catchUpHeight = $0 }
                                } else if model.finishMovedAt != nil {
                                    // The week's delay caught the plan up: the note goes, but its
                                    // undo stays for a few seconds.
                                    FinishMovedNote()
                                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { catchUpHeight = $0 }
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
                            .padding(.top, -HouseScene.overlap)
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.bottom, 24)
                        }
                    }
                    .ignoresSafeArea(edges: .top)
                    .scrollIndicators(.hidden)
                    .statusBarScrim()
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
            .sheet(isPresented: $showLastTen) { LastTenView().paperSheet(Palette.night).zooms(from: "lastten", in: zoom) }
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
        // After Maghrib (and at dawn) the whole Today screen turns to its night theme.
        .environment(\.colorScheme, phase.isDark ? .dark : .light)
        .animation(.easeInOut(duration: 1.2), value: phase)
    }

    private func openReader() {
        model.openReaderAtBookmark()
        showReader()
    }

    /// The day's main action, floating above the tab bar (GLASS.md).
    @ViewBuilder private var mainAction: some View {
        // The one big button follows the day, as the plan does (pray, then read
        // that prayer's pages): at a prayer's time, a pause for it (after
        // Sukoon's pray button); once it's ticked, or between sunrise and Dhuhr,
        // back to the reading while pages are left. Words only: the old hands
        // glyph read as clapping. The hourglass stays while a pause runs.
        let pending = model.settings.pendingPause
        let pausing = model.settings.activePause != nil || pending != nil
        let slot = model.currentPrayer.flatMap { model.prayersPrayed.contains($0) ? nil : $0 }
        let paused = model.state.pausedDays.contains(model.today)
        // A finished plan with no prayer due: the reading, not a pause for no prayer (r36 #8).
        let finished = model.targetToday == 0 && !paused && model.state.isKhatmahGoalFinished
        let readNext = !pausing && slot == nil && !paused
            && ((model.targetToday > 0 && !model.isWirdDone) || finished)
        if model.lightWirdLeads {
            // A finished plan with nothing due: the next step is the light wird, so it is the
            // day's one big button (a vague «متابعة القراءة» led, the real step sat small; r41 #3).
            Button(Copy.Home.lightWird) {
                withAnimation(.spring(response: 0.4)) { model.startLightWird() }
            }
            .buttonStyle(PrimaryButtonStyle())
            .zoomSource("pause", in: zoom)
        } else {
        Button { if readNext { openReader() } else { showPause = true } } label: {
            if let slot = pending?.slot {
                Label(Copy.Pause.confirm(slot), systemImage: "checkmark.circle")
            } else if pausing {
                Label(Copy.Pause.running, systemImage: "hourglass")
            } else if readNext {
                Text(Copy.Reader.keepReading)
            } else {
                // Named for the prayer whose time it is, until it's ticked.
                Text(Copy.Pause.button(slot))
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .zoomSource("pause", in: zoom)
        .accessibilityHint(readNext && !finished ? Copy.Home.pagesLeft(model.pagesLeftToday) : "")
        }
    }

    /// "-screenshot motion" (CI records it as video): the pause grows out of the main button and
    /// shrinks back into it; then the day is read in fifths, so the house's vents light right to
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
        for k in 1...5 {
            let goal = Int((Double(target) * Double(k) / 5).rounded(.up))
            withAnimation(.easeInOut(duration: 0.8)) {
                while model.pagesReadToday < goal { model.markRead(page: page); page += 1 }
            }
            await wait(2.6)
        }
    }

    /// The moon rides high in the painting. On a short band (an SE, or a catch-up day) it landed
    /// on the date (r60), so there it is left out, as it is at the largest text, whose date is two lines.
    private static func sky(_ moment: SkyMoment, band: CGFloat, width: CGFloat) -> SkyMoment {
        guard band < width * 0.8 else { return moment }
        var shorter = moment
        shorter.moon = 0
        return shorter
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
        // 1.06 × width all five vent clusters (x 8%–94% of the painting) stay in view to light.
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

/// The day in one card, like a page of a planner: the five prayers, then today's reading.
/// Tapping the reading line opens the mushaf where you stopped.
struct DayCard: View {
    @Environment(AppModel.self) private var model
    var openReader: () -> Void
    var openLastTen: () -> Void = {}
    /// Where the Last Ten sheet grows from (the line at the top of the card).
    var zoom: Namespace.ID? = nil
    /// «إكمال ختمة رمضان», from the leftover row on Eid and Shawwal days.
    @State private var showFinish = false

    /// Days that are different get a line at the top of the card (see `seasonLine`); the house
    /// above gives up `HouseScene.seasonLineRoom` for it, so the pray button stays above the tray.
    static func hasSeasonLine(_ season: Season, awaitsEidMoon: Bool, ramadanLeftover: Bool = false) -> Bool {
        switch season {
        case .preRamadan, .eid: return true
        // Later in Shawwal, only Ramadan's leftover row (r36 #7).
        case .shawwal: return ramadanLeftover
        default: return season.isLastTenNights || awaitsEidMoon
        }
    }

    var body: some View {
        // A day with no pages set is neither unfinished nor done: it says so, with no count.
        let none = model.targetToday == 0
        let paused = model.state.pausedDays.contains(model.today)
        let done = model.isWirdDone && !none
        // The plan is a finished khatmah: say so, and offer a light wird to keep the habit (r33).
        let finished = none && !paused && model.state.isKhatmahGoalFinished
        VStack(alignment: .leading, spacing: 14) {
            seasonLine
            PrayerStrip()
            DashedDivider()
            Button(action: openReader) {
                HStack(spacing: 12) {
                    // The mushaf in its well; once done the well fills palm, as a deed's tile does.
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(done && !paused ? Palette.onAccent : Palette.ink)
                        .frame(width: 42, height: 42)
                        .background(done && !paused ? Palette.palm : Palette.well, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        // A paused day has no goal on screen: never «اكتملت قراءة اليوم» over «اليوم
                        // استراحة» (r34).
                        Text(done && !paused ? Copy.Home.wirdDone : Copy.Home.wirdLabel)
                            .font(Typo.bodyBold).foregroundStyle(Palette.ink)
                        // Only while the lock really holds apps: they open with the last page.
                        Text(paused ? Copy.Home.pausedToday
                             : finished ? Copy.Home.khatmahDoneLight
                             : none ? Copy.Home.noWirdToday
                             : done ? Copy.Home.pagesToday(model.pagesReadToday)
                             : model.runAtRisk != nil ? Copy.Home.keepsRun(model.pagesLeftToday, model.streak)
                                  : Copy.Home.pagesLeft(model.pagesLeftToday)
                                    // Behind: say the count includes catching up (the note under the
                                    // button has the details), before the apps line.
                                    + (model.catchUp != nil ? Copy.Home.withCatchUp
                                       : (FeatureFlags.lock && model.lock.shieldsUp ? Copy.Home.andAppsOpen : "")))
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // No «١٢ من ٢١» badge beside it: «باقي ٩ صفحات» already says it, and the badge
                    // pushed the line onto two and the pray button into the tray's fade.
                    Spacer(minLength: 8)
                    Chevron()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(none || paused ? "" : Copy.Home.progress(model.pagesReadToday, model.targetToday))
            .accessibilityHint(Copy.Home.continueReading)
            if finished && !model.lightWirdLeads {
                // While a prayer is due the big button is its pause, so the light wird waits here.
                Button(Copy.Home.lightWird) {
                    withAnimation(.spring(response: 0.4)) { model.startLightWird() }
                }
                .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
            }
        }
        .sticker(padding: 16, radius: Metrics.heroRadius, lift: 4)
        .sheet(isPresented: $showFinish) {
            FinishRamadanSheet().presentationDetents([.medium, .large]).paperSheet()
        }
        .task {
            // "eid-finish", "eid-finish-two", "shawwal-finish": the sheet open over Home.
            guard let screen = ScreenshotMode.screen, screen.hasSuffix("-finish") || screen.hasSuffix("-finish-two") else { return }
            try? await Task.sleep(for: .milliseconds(1800))
            if !Task.isCancelled, model.ramadanLeftover != nil { showFinish = true }
        }
    }

    /// Only on days that are different: before Ramadan, the last ten nights, the 29th evening and
    /// Eid. In the last ten it is the way into the nights' page, so it is raised with a chevron
    /// (PRESSABLE); the others only say what day it is, so they lie flat.
    /// The sighting's result: «غدًا» in the evening, «اليوم» once midnight has turned the date (r37 #5).
    private func moonResult(_ length: Int) -> String {
        let pastMidnight = model.civilToday != model.nightDay
        if length == 30 { return pastMidnight ? Copy.Season.ramadanToday : Copy.Season.ramadanTomorrow }
        return pastMidnight ? Copy.Season.eidToday : Copy.Season.eidTomorrow
    }

    @ViewBuilder private var seasonLine: some View {
        // Keep the trail accessible on night 30, alongside the quieter sighting action.
        if case let .ramadan(_, _, tonight?) = model.season, model.season.isLastTenNights {
            LastTenButton(text: model.season.isOddLastTenNight
                          ? "\(Copy.Season.night(tonight))، \(Copy.Season.maybeQadr)"
                          : Copy.Season.lastTenNight(tonight),
                          action: openLastTen)
            .modifier(OptionalZoomSource(id: "lastten", namespace: zoom))
        }

        if let length = model.eidMoonLength {
            if model.moonChangedAt != nil {
                HStack(spacing: 12) {
                    NoteLine(text: moonResult(length),
                             size: 14, align: .leading)
                    Spacer(minLength: 8)
                    Button(Copy.Circle.undo, action: model.changeEidMoon)
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                }
            } else if model.eidMoonChosen {
                // Chosen earlier: the result, not the opposite sighting (r36).
                HStack(spacing: 12) {
                    NoteLine(text: moonResult(length),
                             size: 14, align: .leading)
                    Spacer(minLength: 8)
                    Button(Copy.Season.moonChange, action: model.clearEidMoonChoice)
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                        .accessibilityLabel(Copy.Season.moonChangeLabel)
                }
            } else {
                // The choice is a glass capsule like the day card's other small actions: as quiet
                // text it read as a bold label under the line (r35).
                VStack(alignment: .leading, spacing: 8) {
                    NoteLine(text: length == 29 ? Copy.Season.eidMoon : Copy.Season.possibleEid,
                             size: 14, align: .leading)
                    Button(length == 29 ? Copy.Season.moonNotSeen : Copy.Season.moonSeen, action: model.changeEidMoon)
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                        .multilineTextAlignment(.leading)
                }
            }
        } else if case let .preRamadan(daysLeft) = model.season {
            NoteLine(text: Copy.Season.preRamadan(daysLeft), size: 14, align: .leading)
        } else if case .eid = model.season {
            VStack(alignment: .leading, spacing: 10) {
                NoteLine(text: "\(Copy.Season.eid(1))، \(Copy.Season.eidBody)", size: 14, align: .leading)
                leftoverRow
            }
        } else if case .shawwal = model.season {
            leftoverRow
        }
    }

    /// Ramadan's khatmah unfinished past its day: what's left, as the way into its two finishes
    /// («إكمال ختمة رمضان»). From Eid through Shawwal, so a family that skipped Eid finds it on
    /// the 4th; gone once a new finish day is accepted (r36 #7).
    @ViewBuilder private var leftoverRow: some View {
        if let left = model.ramadanLeftover {
            SeasonLineButton(text: Copy.Home.ramadanLeftover(left, rounds: model.khatmahRounds),
                             hint: Copy.Shawwal.finishRamadanTitle) { showFinish = true }
        }
    }
}

/// `zoomSource` when there is a namespace to zoom in.
private struct OptionalZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID?
    func body(content: Content) -> some View {
        if let namespace { content.zoomSource(id, in: namespace) } else { content }
    }
}

/// Shown under the day card when a khatmah has fallen behind: the new numbers, said kindly, and
/// one way to make it lighter. A frosted card with readable text and a real button (it was a
/// dashed see-through note with small text and a small blue link; the owner, 17 Dec 2026, on Home's
/// bottom: "needs work in terms of accessibility"). Never red.
struct CatchUpNote: View {
    @Environment(AppModel.self) private var model
    let info: CatchUp

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let end = model.khatmahEnd
            Text(Copy.Home.catchUpTitle(info.perDay, until: end.map(model.hijriDayMonth) ?? ""))
                .font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if model.finishMovedAt != nil {
                FinishMovedLine()
            } else {
                Button {
                    withAnimation(.spring(response: 0.4)) { model.moveFinishAWeekLater() }
                } label: {
                    Text(Copy.Home.catchUpLighter(info.perDayIfExtended, until: end.map { model.hijriDayMonth($0.adding(days: 7)) } ?? ""))
                        .font(Typo.ui(14, .bold))
                        // As many lines as it needs: its end, the pages a day, is what is being chosen.
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .frosted(radius: Metrics.cardRadius)
    }
}

/// «أُجّلت الختمة أسبوعًا» with its undo, for the few seconds after the tap.
private struct FinishMovedLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            Text(Copy.Home.finishMoved(until: model.khatmahEnd.map(model.hijriDayMonth) ?? "")).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(Copy.Circle.undo) {
                withAnimation(.spring(response: 0.4)) { model.undoFinishMove() }
            }
            .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
        }
    }
}

/// When the delay caught the plan up and the catch-up note has gone.
private struct FinishMovedNote: View {
    var body: some View {
        FinishMovedLine()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .frosted(radius: Metrics.cardRadius)
            .transition(.opacity)
    }
}

/// The whole reading plan, with a way back to any gaps after reaching the final page.
private struct HomeKhatmahCard: View {
    @Environment(AppModel.self) private var model
    let showReader: () -> Void
    @State private var confirmingPaper = false

    var body: some View {
        if model.settings.scheduledGoal != nil {
            VStack(spacing: 16) {
                // The warm-up's pages don't carry into Ramadan's khatmah (startFreshRound), so before
                // it starts the card says when and where it begins instead of a juz count (r33).
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: Copy.Home.ramadanKhatmahTitle, trailing: nil)
                    Text(Copy.Home.ramadanKhatmahStarts).font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel(padding: 16)
                // A round still open before Ramadan keeps its way to finish the pages it skipped,
                // or confirm them read on paper: the scheduled card hid both, and 1 Ramadan starts
                // afresh, so this is its last chance to count (r34 #8).
                if let gap = openGap {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader(title: Copy.Home.khatmahTitle, trailing: nil)
                        gapActions(gap)
                    }
                    .panel(padding: 16)
                }
            }
        } else {
            plan
        }
    }

    /// The first page the open round skipped, unless the round is complete.
    private var openGap: Int? {
        WirdPlanner.khatmahProgress(for: model.state).isComplete ? nil : model.state.firstKhatmahGap
    }

    /// What's left of the round, the way back to it, and «قرأتُها ورقيًّا».
    @ViewBuilder private func gapActions(_ gap: Int) -> some View {
        Text(Copy.Home.khatmahRemaining(Quran.pageCount - model.state.khatmahPages.count))
            .font(Typo.bodyBold).foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 12)
        Button(Copy.Home.continueRemaining) {
            model.openPersonalReader(at: gap)
            showReader()
        }
        .buttonStyle(SecondaryButtonStyle(height: 44))
        Button(Copy.Home.readOnPaper) { confirmingPaper = true }
            .buttonStyle(QuietButtonStyle())
            .frame(maxWidth: .infinity)
            .confirmationDialog(Copy.Home.confirmPaperTitle, isPresented: $confirmingPaper,
                                titleVisibility: .visible) {
                Button(Copy.Home.confirmPaper) { model.confirmPaperReading() }
                Button(Copy.Common.cancel, role: .cancel) {}
            } message: {
                Text(Copy.Home.confirmPaperBody)
            }
    }

    private var plan: some View {
        let state = model.state
        let progress = WirdPlanner.khatmahProgress(for: state)
        // A finished plan says so alone; the next round's gap isn't this plan's (r28 #12).
        let gap = progress.isComplete ? nil : state.firstKhatmahGap
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: Copy.Home.khatmahTitle, trailing: finishLine(complete: progress.isComplete))
                KhatmahBar(fraction: progress.fraction).padding(.top, 14)
                let count = Text(progress.isComplete ? Copy.Circle.completed : Copy.Home.juzRead(progress.juzRead, of: totalJuz))
                    .font(Typo.ui(14, .bold)).foregroundStyle(Palette.ink)
                Group {
                    if !progress.isComplete && gap == nil {
                        let sura = model.quran.headerSura(ofPage: state.nextPage)
                        let place = Text(Copy.Home.continueFrom(sura.name)).font(Typo.small).foregroundStyle(Palette.ink2)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                count.fixedSize()
                                Spacer(minLength: 0)
                                place.fixedSize()
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                count
                                place
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        count
                    }
                }
                .padding(.top, 10)
            }
            .accessibilityElement(children: .combine)
            if !progress.isComplete, ForecastRow.has(model) {
                DashedDivider().padding(.vertical, 12)
                ForecastRow()
            }
            if let gap { gapActions(gap) }
        }
        .panel(padding: 16)
    }

    private var totalJuz: Int {
        if case let .khatmah(count, _, _, _) = model.state.goal { return count * Quran.juzCount }
        return Quran.juzCount
    }

    private func finishLine(complete: Bool) -> String? {
        guard case let .khatmah(_, _, end, _) = model.state.goal, !complete, model.today <= end else { return nil }
        let finish = model.hijri.date(for: end)
        return Copy.Home.khatmahFinish(finish.day, month: ArabicDate.monthName(finish.month, genitive: true))
    }
}

/// One way into the Family tab. Keep the faces in the same order and leave inviting there.
/// Its title is the house's name, the Family tab's own title, so the card reads as the door to that
/// page rather than a copy of its «أهل البيت اليوم» card (and «اليوم» isn't said twice in a line).
private struct HomeFamilyCard: View {
    let circle: ReadingCircle
    let myID: String
    var openFamily: () -> Void

    var body: some View {
        Button(action: openFamily) {
            VStack(alignment: .leading, spacing: 12) {
                let name = Text(circle.name).font(Typo.display(17)).foregroundStyle(Palette.ink)
                let count = Copy.Circle.todaySummary(circle).map {
                    Text($0).font(Typo.captionBold).foregroundStyle(Palette.ink2)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        name.fixedSize()
                        Spacer(minLength: 0)
                        if let count { count.fixedSize() }
                        Chevron()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            name.fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Chevron()
                        }
                        if let count { count.fixedSize(horizontal: false, vertical: true) }
                    }
                }
                FacesRow(circle: circle, myID: myID, seats: 6) { EmptyView() }
            }
            .panel(padding: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

/// The current prayer has its name in full ink. The header counts down to the next one.
struct PrayerStrip: View {
    @Environment(AppModel.self) private var model
    /// A prayer tapped before its time: asked first, since a stray tap used to log it (and drop
    /// its reminder). Logging early stays possible for those who join two prayers, as travellers do.
    @State private var early: PrayerSlot?
    @State private var showTimes = false

    private var title: String {
        // No pages to split today (a finished plan, a rest day): the prayers alone (r36 #8).
        guard model.settings.splitAfterPrayers, model.targetToday > 0,
              !model.state.pausedDays.contains(model.today) else { return Copy.Home.prayersTitle }
        let selected = model.settings.readingSlots.intersection(PrayerSlot.obligatory)
        return selected.isEmpty || selected.count == PrayerSlot.obligatory.count
            ? Copy.Home.afterEachPrayer : Copy.Home.afterSelectedPrayers
    }

    var body: some View {
        let next = model.nextPrayer
        let split = model.livePrayerSplit
        // Pages under one prayer only, the one that matters now: «٣ صفحات» three times over was
        // noise (the owner's calm screens). VoiceOver still hears each prayer's own.
        let current = model.currentPrayer.flatMap { PrayerSlot.obligatory.firstIndex(of: $0) }
        let shown = current.flatMap { split[$0] > 0 ? $0 : nil } ?? split.firstIndex { $0 > 0 }
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: title,
                          trailing: next.map { "\(Copy.Prayer.name($0.slot)) بعد \(ArabicDate.countdown(from: model.now, to: $0.time))" },
                          action: { showTimes = true })
                .accessibilityHint(Copy.Prayer.timesTitle)
            PrayerChoices { i, slot, asRow in
                // Only a prayer whose time has come today: before Fajr, last night's Isha
                // isn't in today's row.
                let times = model.prayerDayTimes
                let isNow = model.currentPrayer == slot
                    && (times?.time(slot).map { $0 <= model.now } ?? false)
                PrayerStep(slot: slot,
                           time: times?.time(slot)?.clock(model.timeZone).arabicDigits ?? "–",
                           pages: split[i],
                           showsPages: i == shown,
                           prayed: model.prayersPrayed.contains(slot),
                           isNow: isNow, asRow: asRow) {
                    if model.isAheadOfTime(slot) { early = slot } else { model.togglePrayer(slot) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.prayersPrayed)
        .sheet(isPresented: $showTimes) {
            PrayerTimesSheet().presentationDetents([.height(520), .large]).paperSheet()
        }
        .task {
            guard ScreenshotMode.screen?.hasPrefix("home-times") == true else { return }
            try? await Task.sleep(for: .milliseconds(1800))
            if !Task.isCancelled { showTimes = true }
        }
        .confirmationDialog(early.map { Copy.Home.earlyPrayerTitle($0) } ?? "",
                            isPresented: Binding(get: { early != nil }, set: { if !$0 { early = nil } }),
                            titleVisibility: .visible, presenting: early) { slot in
            Button(Copy.Home.earlyPrayerLog) { model.togglePrayer(slot) }
            Button(Copy.Common.cancel, role: .cancel) {}
        } message: { _ in
            Text(Copy.Home.earlyPrayerBody)
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

struct PrayerStep: View {
    let slot: PrayerSlot
    /// Said by VoiceOver only: a time under all five was noise (the owner's calm screens), and the
    /// row's heading opens the day's times.
    let time: String
    let pages: Int
    /// Only the prayer that matters now says its pages (the row layout, at large text, says all).
    var showsPages = true
    let prayed: Bool
    let isNow: Bool
    /// iOS's Differentiate Without Color: a prayed prayer also shows a bare check by its name, not
    /// only its lit picture (r39 #14).
    @Environment(\.accessibilityDifferentiateWithoutColor) private var withoutColour
    let asRow: Bool
    let action: () -> Void

    var body: some View {
        Group {
            if asRow {
                Button(action: action) {
                    HStack(spacing: 8) {
                        PrayerAllocationRow(slot: slot, title: Copy.Prayer.name(slot), pages: pages,
                                            lit: prayed, titleColor: isNow ? Palette.ink : Palette.ink2)
                        // Beside words this large the lit picture is small, and its colour alone said prayed.
                        // The check's place is kept, so the pages stay in one column.
                        ListCheck(kind: .done, size: 20).opacity(prayed ? 1 : 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FlatPressStyle())
            } else {
                column
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.prayerStep(Copy.Prayer.name(slot), time: time, pages: pages))
        // The prayer of now is only bold to the eye; VoiceOver says it.
        .accessibilityValue(prayed ? Copy.Home.prayed : (isNow ? Copy.Home.prayerNow : ""))
        .accessibilityHint(Copy.Home.prayerHint(prayed: prayed))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private var column: some View {
        VStack(spacing: 6) {
            Button(action: action) {
                // The prayer's own sky, a small painting in the card. It lights up once prayed; a
                // prayer not prayed yet is faded, as onboarding shows a prayer not chosen. No ring and
                // no badge (owner, 17 Dec 2026: the corner tick and the yellow ring looked bad). The
                // prayer of now is the one with its name in full ink and its pages under it. The
                // glass rim stays clear over a faded sky: a pane waiting for its light.
                // Colour means prayed, and only that: the prayer of now stands out by how solid its
                // picture is, still grey (in half its colour, Asr looked prayed like the two before it).
                // Not as faint as the rest: at Isha the half-faded night sky took the card's own dark
                // and the one tile the screen is about looked empty (r41 #4).
                PrayerSky(slot: slot, side: 54)
                    .saturation(prayed ? 1 : 0.12)
                    .opacity(prayed ? 1 : (isNow ? 0.8 : 0.5))
                    .glassRim(radius: 16)
                    .animation(.easeInOut(duration: 0.5), value: prayed)
            }
            .buttonStyle(StepButtonStyle())
            // Each sits in a fifth of the card: at large text sizes the names ran into each other
            // and «٤ صفحات» broke mid-word (r62), so they shrink to fit on one line instead.
            HStack(spacing: 3) {
                if prayed && withoutColour {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Palette.palmDeep)
                }
                Text(Copy.Prayer.name(slot)).font(Typo.ui(12.5, isNow ? .bold : .medium))
                    .foregroundStyle(isNow ? Palette.ink : Palette.ink2)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
            if pages > 0 && showsPages {
                Text(Copy.Common.pages(pages)).font(Typo.smallBold).foregroundStyle(Palette.ink2)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
        }
        // The name and pages answer a tap too, as in setup and in the row layout: only the
        // picture did, and at Isha the pale name stood out more than the faded sky (r31).
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
    }
}

extension AppModel {
    /// A finished plan, no pages set, and no prayer or pause due: Home's big button starts the
    /// light wird rather than offering to read on (r41 #3).
    var lightWirdLeads: Bool {
        let pausing = settings.activePause != nil || settings.pendingPause != nil
        let slot = currentPrayer.flatMap { prayersPrayed.contains($0) ? nil : $0 }
        return !pausing && slot == nil && !state.pausedDays.contains(today)
            && targetToday == 0 && state.isKhatmahGoalFinished
    }
}
