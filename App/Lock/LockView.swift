#if LOCK      // App/Lock/AppLock.swift
import FamilyControls
import SwiftUI
import WirdCore

/// «القفل», which is Plus's: the apps you chose stay locked each day until today's reading is done, and at each prayer's
/// time. Built as Home is: what the lock is doing, over the sky; the house's wall with the apps in its windows
/// (`LockScene`); a card with the apps, the two locks and the short unlock; and the one thing there is to do, over the tabs.
/// Without Plus the same page plays a day of it, over what the lock does and the way to Plus.
struct LockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var openReader: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var paywall = false
    /// As in `PlusRow`: the page stays what it was until the page about Plus has gone.
    @State private var stays = false
    /// The day played without Plus.
    @State private var read = LockDay.startsOpen ? 1 : LockDay.begun
    @State private var clear = LockDay.startsOpen
    /// How tall the words over the sky are: the wall begins under them, however many lines they take.
    @State private var worded: CGFloat = 62

    private var plus: Bool { model.isPremium && !stays }

    var body: some View {
        let lock = model.lock, moment = model.skyMoment, state = state
        let moves = Animation.spring(response: 0.4, dampingFraction: 0.85)
        GeometryReader { geo in
            let side = geo.size.width, lag = Depth.lag(reduceMotion), rest = geo.safeAreaInsets.top + Metrics.tabTop
            let top = rest + worded + 14 - side * LockScene.sky
            ScrollView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        LockScene(moment: moment, progress: state.ring, clear: plus ? !lock.shieldsUp : clear)
                            .frame(height: top + side)
                        header(state, dark: moment.dominant.isDark)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { worded = $0 }
                            .nearest(rest: rest, lag: lag)
                            .padding(.top, rest)
                            .padding(.horizontal, Metrics.gutter)
                    }
                    VStack(spacing: Metrics.cardGap) {
                        if let error = lock.lastError {
                            Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if !plus { offer.transition(.inTurn) } else if lock.access == .approved { controls.transition(.inTurn) }
                        // Said while the apps are being chosen, not every day after.
                        if plus, lock.access != .approved || lock.chosenCount == 0 {
                            NoteLine(text: Copy.Lock.privacy, size: 14, color: Palette.inkSoft)
                        }
                    }
                    .contentTransition(.identity)
                    // On the sand, a little under the wall; on an SE up on the wall itself, just under its windows, or both
                    // switches were behind the button.
                    .padding(.top, geo.size.height < 620 ? 14 - side * 0.14 : 22 - side * (1 - LockScene.foot))
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 24)
                }
                .pullsNoFurther()
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .statusBarScrim(ScreenTop(painting: .house, moment: moment, foot: top + side * LockScene.foot, lag: lag))
            .tabBarScrim()
            .floatingAction {
                if let action = state.action {
                    button(action).id(action).transition(.inTurn)
                        .padding(.horizontal, Metrics.gutter).padding(.bottom, 14)
                }
            }
            .settlesFirst(state.action)
            // What is under it closes up, or makes way, once the words and the button have gone.
            .animation(moves.onceGone, value: plus)
            .animation(moves.onceGone, value: plus ? state.title : "")
            .animation(moves.onceGone, value: state.action)
            .animation(moves.onceGone, value: shortUnlockShows)
        }
        .paintedPage(.house, at: moment)
        .task(id: !plus && !paywall) { if !plus, !paywall { await LockDay.play(read: $read, clear: $clear) } }
        .familyActivityPicker(isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            if open { draft = lock.selection; return }
            lock.choose(draft)
            model.syncLock()
        }
        .sheet(isPresented: $paywall, onDismiss: { withAnimation(.easeOut(duration: 0.25).onceGone) { stays = false } }) {
            // The page has shown what it brings already.
            PaywallView(atPrices: true).plusSheet()
        }
        .speaks(model.lock.lastError)
        // Like Home and the family's house, the page follows the hour: after Maghrib it turns to
        // the night theme (it stayed on the noon sky and cream cards at Isha).
        .environment(\.colorScheme, model.skyPhase.isDark ? .dark : .light)
    }

    /// Over the sky, as the family's name is, and as large.
    private func header(_ state: Status, dark: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(state.title).font(Typo.screenTitle).foregroundStyle(Palette.ink)
            if !state.words.isEmpty { Text(state.words).font(Typo.ui(15, .medium)).foregroundStyle(Palette.ink.opacity(0.88)) }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .shadow(color: (dark ? Color.black : Color.white).opacity(0.35), radius: 6)
        .takesTurns(state.title, at: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        // The day played without Plus changes by itself: its first words say it all.
        .accessibilityLabel(plus ? "\(state.title)، \(state.words)" : Copy.Lock.offerWaits)
        .accessibilityAddTraits(.isHeader)
    }

    /// What the lock does, for whoever hasn't Plus.
    private var offer: some View {
        GroupCard {
            ListRow(symbol: "book.closed.fill", title: Copy.Paywall.apps) {}
            RowDivider()
            ListRow(symbol: "clock.fill", title: Copy.Lock.prayersTitle) {}
            RowDivider()
            ListRow(symbol: "phone.fill", title: Copy.Lock.calls) {}
        }
    }

    // MARK: What the lock is doing

    private enum Action { case allow, choose, resume, logPrayer, read, plus }

    private struct Status {
        var title: String, words: String
        /// How far what is waited for has come; nil where nothing is.
        var ring: Double?
        var action: Action?
    }

    private var state: Status {
        let lock = model.lock, on = model.settings.lockEnabled, atPrayers = model.locksAtPrayers
        if !plus {
            return Status(title: clear ? Copy.Lock.offerOpens : Copy.Lock.offerWaits,
                          words: clear ? Copy.Lock.openBody : Copy.Lock.lockedBody(9), ring: read, action: .plus)
        }
        if lock.shieldsUp, lock.inPrayerPause {
            return Status(title: Copy.Lock.prayerTitle, words: Copy.Lock.prayerBody,
                          ring: model.settings.activePause.map { gone(from: $0.start, to: $0.end) })
        }
        if let held = lock.held, let slot = lock.heldPrayer {
            return Status(title: Copy.Lock.heldTitle(slot), words: Copy.Lock.heldBody(held.end.clock(model.timeZone).arabicDigits),
                          ring: gone(from: held.start, to: held.end), action: .logPrayer)
        }
        if lock.access != .approved { return Status(title: Copy.Lock.accessTitle, words: Copy.Lock.accessBody, action: .allow) }
        if lock.chosenCount == 0 { return Status(title: Copy.Lock.noAppsTitle, words: Copy.Lock.noAppsBody, action: .choose) }
        if !on && !atPrayers { return Status(title: Copy.Lock.offTitle, words: Copy.Lock.offBody) }
        if let until = lock.locksAgain {
            return Status(title: Copy.Lock.briefTitle, words: Copy.Lock.briefBody(until.clock(model.timeZone).arabicDigits),
                          ring: lock.progress.readingHolds(at: until) ? model.todayRecord.progress : nil)
        }
        if on && model.inEidQuiet { return Status(title: Copy.Lock.eidTitle, words: Copy.Lock.eidBody) }
        if lock.progress.isPausedToday { return Status(title: Copy.Lock.pausedTitle, words: Copy.Lock.pausedBody, action: .resume) }
        if !on { return Status(title: Copy.Lock.openTitle, words: lock.nextPrayer.map(Copy.Lock.untilPrayer) ?? "") }
        if model.targetToday == 0 { return Status(title: Copy.Lock.openTitle, words: Copy.Lock.noReadingBody) }
        if model.isWirdDone { return Status(title: Copy.Lock.openTitle, words: Copy.Lock.openBody, ring: 1) }
        return Status(title: Copy.Lock.lockedTitle, words: Copy.Lock.lockedBody(model.pagesLeftToday), ring: model.todayRecord.progress, action: .read)
    }

    private func gone(from start: Date, to end: Date) -> Double {
        min(1, max(0, model.now.timeIntervalSince(start) / max(1, end.timeIntervalSince(start))))
    }

    private func button(_ action: Action) -> some View {
        Group {
            switch action {
            case .allow: Button(Copy.Lock.allow, action: begin).buttonStyle(PrimaryButtonStyle())
            case .choose: Button(Copy.Lock.chooseApps, action: begin).buttonStyle(PrimaryButtonStyle())
            case .resume: Button(Copy.Lock.resumeToday) { model.pauseToday() }.buttonStyle(SecondaryButtonStyle())
            case .read: Button(Copy.Reader.keepReading, action: openReader).buttonStyle(PrimaryButtonStyle())
            case .logPrayer:
                Button(Copy.Notify.logPrayer) {
                    if let slot = model.logHeldPrayer() { VoiceOver.say(Copy.Pause.logged(slot)) }
                }
                .buttonStyle(PrimaryButtonStyle())
            case .plus:
                Button(model.store.offersTrial ? Copy.Paywall.freeFor(model.store.trialLength) : Copy.Paywall.seeOptions) { stays = true; paywall = true }
                    .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
            }
        }
    }

    // MARK: The card

    /// While the apps are locked, and on through its five minutes, though it can't be pressed then: gone with the press, it
    /// left the next thing under the finger.
    private var shortUnlockShows: Bool {
        let lock = model.lock
        return (lock.shieldsUp || lock.inShortUnlock) && !lock.inPrayerPause
    }

    /// One row each: the apps, what locks them, and five minutes when they're needed (three times a day).
    private var controls: some View {
        let lock = model.lock
        return GroupCard {
            if lock.chosenCount > 0 {
                Button(action: choose) {
                    ListRow(symbol: "square.grid.2x2.fill", title: Copy.Lock.appsTitle, stacksAtLargeText: true) {
                        // One piece: at the largest text it goes under the name, and the arrow went under the icons.
                        HStack(spacing: 12) {
                            icons
                            Chevron()
                        }
                    }
                }
                .buttonStyle(FlatPressStyle())
                .accessibilityValue(Copy.Lock.chosen(lock.chosenCount))
                RowDivider()
            }
            toggle("book.closed.fill", Copy.Lock.enableTitle, Binding(get: { model.settings.lockEnabled }, set: { setOn($0) }))
            RowDivider()
            toggle("clock.fill", Copy.Lock.prayersTitle, Binding(get: { model.locksAtPrayers }, set: { setPrayers($0) }))
            if shortUnlockShows {
                let left = lock.progress.emergencyLeft
                RowDivider().transition(.inTurn)
                ListRow(symbol: "timer", title: Copy.Lock.shortTitle, subtitle: Copy.Lock.emergencyLeft(left),
                        stacksAtLargeText: true, controlSpeaks: true) {
                    Button(Copy.Lock.shortMinutes) {
                        if model.lock.shortUnlock() { VoiceOver.say(Copy.Lock.briefTitle) }
                        model.syncLock()
                    }
                        .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                        .fixedSize()
                        .disabled(left == 0 || lock.inShortUnlock)
                        .accessibilityLabel(Copy.Lock.shortButton)
                }
                .transition(.inTurn)
            }
        }
    }

    private func toggle(_ symbol: String, _ title: String, _ on: Binding<Bool>) -> some View {
        ListRow(symbol: symbol, title: title, controlSpeaks: true) {
            Toggle(title, isOn: on).toggleStyle(SwitchStyle())
        }
    }

    /// The first three of the chosen, one over the edge of the next (their real icons on a phone, a typical set in the
    /// demo). Sites have none.
    private var icons: some View {
        let lock = model.lock
        return HStack(spacing: -8) {
            if lock.live {
                let apps = Array(lock.selection.applicationTokens.prefix(3))
                ForEach(apps, id: \.self) { token in ChosenApp { Label(token).labelStyle(.iconOnly) } }
                ForEach(Array(lock.selection.categoryTokens.prefix(3 - apps.count)), id: \.self) { token in
                    ChosenApp { Label(token).labelStyle(.iconOnly) }
                }
            } else {
                ForEach(["demo-app-youtube", "demo-app-instagram", "demo-app-tiktok"], id: \.self) { name in
                    ChosenApp { Image(name).resizable() }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func choose() {
        if model.lock.live { picking = true }
    }

    // MARK: Actions

    private func setPrayers(_ on: Bool) {
        model.settings.prayerLock = on
        if on { complete() }
    }

    private func setOn(_ on: Bool) {
        model.settings.lockEnabled = on
        if on {
            Analytics.track(.lockEnabled)
            complete()
        }
    }

    /// The page's own button, for what is missing: with neither switch on it is also how the lock begins. One that is on
    /// already is left alone (it switched the reading's lock on for whoever had chosen the prayers' only).
    private func begin() {
        if model.locksUntilRead || model.locksAtPrayers { complete() } else { setOn(true) }
    }

    /// What a lock switched on still needs: Apple's permission, then the apps.
    private func complete() {
        Task {
            if model.lock.access != .approved { await model.lock.requestAccess() }
            model.syncLock()
            if model.lock.access == .approved, model.lock.chosenCount == 0 { choose() }
        }
    }
}

/// A chosen app's icon in the card's first row.
private struct ChosenApp<Icon: View>: View {
    @ViewBuilder var icon: Icon

    var body: some View {
        let face = RoundedRectangle(cornerRadius: 9, style: .continuous)
        icon.frame(width: 32, height: 32).clipShape(face)
            .background { face.inset(by: -2).fill(Palette.card) }
    }
}
#endif
