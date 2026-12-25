#if LOCK      // App/Lock/AppLock.swift
import FamilyControls
import SwiftUI
import WirdCore

/// «القفل», which is Plus's: the apps you chose stay locked each day until today's reading is done, and at each prayer's
/// time. Top to bottom: the apps behind their glass, or clear of it (`LockScene`); what the lock is doing, and the one thing
/// there is to do about it; then a card with the apps, the two locks and the short unlock. Without Plus, `LockOffer`.
struct LockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var openReader: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var paywall = false
    /// As in `PlusRow`: the page stays what it was until the page about Plus has gone.
    @State private var stays = false
    /// How tall what stands under the picture is on the page without Plus. The picture takes what is left, so that the
    /// button is never behind the tabs: on an SE it was.
    @State private var offer: CGFloat = 320

    var body: some View {
        let lock = model.lock
        GeometryReader { geo in
            let tall = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom, seen = geo.size.height + geo.safeAreaInsets.top
            ScrollView {
                if model.isPremium && !stays {
                    page(scene: tall < 700 ? 200 : min(340, tall * 0.38), clock: geo.safeAreaInsets.top).transition(.inTurn)
                } else {
                    LockOffer(scene: max(180, min(440, seen - offer - 16)), clock: geo.safeAreaInsets.top, under: $offer, plays: !paywall) { stays = true; paywall = true }
                        .transition(.inTurn)
                }
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .statusBarScrim(after: tall * 0.26)
            .tabBarScrim()
        }
        .plainPage()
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

    private func page(scene: CGFloat, clock: CGFloat) -> some View {
        let lock = model.lock, state = state
        let moves = Animation.spring(response: 0.4, dampingFraction: 0.85)
        return VStack(spacing: 0) {
            LockScene(progress: state.ring, clear: !lock.shieldsUp, height: scene, clock: clock)
            VStack(spacing: 4) {
                Text(state.title).font(Typo.display(32)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if !state.words.isEmpty {
                    Text(state.words).font(Typo.body).foregroundStyle(Palette.inkSoft)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .takesTurns(state.title)
            .padding(.top, 10)
            if let error = lock.lastError {
                Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft).multilineTextAlignment(.center).padding(.top, 6)
            }
            if let action = state.action {
                button(action).padding(.top, 18).transition(.inTurn)
            }
            if lock.access == .approved {
                controls.padding(.top, 18)
            }
            // Said while the apps are being chosen, not every day after.
            if lock.access != .approved || lock.chosenCount == 0 {
                Text(Copy.Lock.privacy)
                    .font(Typo.small).foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.top, 16)
            }
        }
        .padding(.bottom, 24)
        .contentTransition(.identity)
        .settlesFirst(state.action)
        // What is under it closes up, or makes way, once the words and the button have gone.
        .animation(moves.onceGone, value: state.title)
        .animation(moves.onceGone, value: state.action)
        .animation(moves.onceGone, value: shortUnlockShows)
    }

    // MARK: What the lock is doing

    private enum Action { case allow, choose, resume, logPrayer, read }

    private struct Status {
        var title: String, words: String
        /// How far what is waited for has come; nil where nothing is.
        var ring: Double?
        var action: Action?
    }

    private var state: Status {
        let lock = model.lock, on = model.settings.lockEnabled, atPrayers = model.locksAtPrayers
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
            }
        }
        .padding(.horizontal, Metrics.gutter)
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
                        icons
                        Chevron()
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
        .padding(.horizontal, Metrics.gutter)
    }

    private func toggle(_ symbol: String, _ title: String, _ on: Binding<Bool>) -> some View {
        ListRow(symbol: symbol, title: title, controlSpeaks: true) {
            Toggle(title, isOn: on).labelsHidden().toggleStyle(SwitchStyle())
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

/// The «القفل» tab for whoever hasn't Plus: what the lock does, seen before it is read, and the way to it.
private struct LockOffer: View {
    let scene: CGFloat, clock: CGFloat
    @Binding var under: CGFloat
    /// Not under the page about Plus, where nobody sees it.
    let plays: Bool
    let open: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var read = LockDay.startsOpen ? 1 : LockDay.begun
    @State private var clear = LockDay.startsOpen

    var body: some View {
        VStack(spacing: 0) {
            LockScene(progress: read, clear: clear, height: scene, clock: clock)
            words.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { under = $0 }
        }
        .task(id: plays) { if plays { await LockDay.play(read: $read, clear: $clear) } }
    }

    private var words: some View {
        let large = typeSize.isAccessibilitySize
        return VStack(spacing: 0) {
            // Always as tall as the longer of the two: at the largest text that is two lines, and the page moved with each day.
            ZStack {
                Text(Copy.Lock.offerWaits).hidden()
                Text(clear ? Copy.Lock.offerOpens : Copy.Lock.offerWaits).takesTurns(clear)
            }
                .font(Typo.display(34)).foregroundStyle(Palette.ink)
                .lineLimit(large ? nil : 1).minimumScaleFactor(large ? 1 : 0.6)
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Copy.Lock.offerWaits)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 10)
            GroupCard {
                PlusBenefit(symbol: "book.closed.fill", name: Copy.Paywall.apps)
                PlusBenefit(symbol: "clock.fill", name: Copy.Lock.prayersTitle)
                PlusBenefit(symbol: "phone.fill", name: Copy.Lock.calls)
            }
            .padding(.top, 18)
            Button(model.store.offersTrial ? Copy.Paywall.freeFor(model.store.trialLength) : Copy.Paywall.seeOptions, action: open)
                .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
                .padding(.top, 14)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 20)
    }
}
#endif
