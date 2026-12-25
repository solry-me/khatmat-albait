#if LOCK      // App/Lock/AppLock.swift
import FamilyControls
import SwiftUI
import WirdCore

/// «القفل», which is Plus's: the apps you chose stay locked each day until today's reading is done, and at each prayer's
/// time. Without Plus the page says so, and leads to it (`LockOffer`). With it, top to bottom: what the lock is doing right now (with the one thing that opens it: today's pages, or the prayer), the
/// chosen apps, then the short unlock and the two switches. Before Screen Time access is granted, a card explains it first
/// (Apple asks twice).
struct LockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var openReader: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var paywall = false
    /// As in `PlusRow`: the page stays what it was until the page about Plus has gone.
    @State private var stays = false

    /// Holding the apps now.
    private var locked: Bool { model.lock.shieldsUp }

    var body: some View {
        let lock = model.lock
        let moves = Animation.spring(response: 0.4, dampingFraction: 0.85)
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.cardGap) {
                ScreenHeader(title: Copy.Lock.title)
                    .padding(.top, 8)

                if model.isPremium && !stays {
                    if lock.access != .approved { accessCard }
                    statusCard
                    appsCard
                    controlsCard
                } else {
                    LockOffer { stays = true; paywall = true }
                }

                // Said while the apps are being chosen, not every day after.
                if model.isPremium && !stays, lock.access != .approved || lock.chosenCount == 0 {
                    Text(Copy.Lock.privacy)
                        .font(Typo.small).foregroundStyle(Palette.inkSoft)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
            // All the cards together: moving by itself, the first one grew over the next, which had already jumped down.
            .contentTransition(.identity)
            .animation(locked ? moves : moves.onceGone, value: locked)
            // The switch too, with the apps open anyway (today's reading done, Eid): nothing moved then, and the last card
            // went half transparent over the one that had jumped down onto it.
            .animation(moves.onceGone, value: model.settings.lockEnabled)
            .animation(moves.onceGone, value: model.locksAtPrayers)
            .animation(moves.onceGone, value: lock.heldPrayer)
        }
        .scrollIndicators(.hidden)
        .statusBarScrim()
        .tabBarScrim()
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

    // MARK: Cards

    /// Before Screen Time access: what it's for, and that Apple asks twice.
    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // Neutral: the saffron button under it is the one thing to press here.
                IconTile(symbol: "hand.raised.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Lock.accessTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(Copy.Lock.accessBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let error = model.lock.lastError {
                Text(error).font(Typo.small).foregroundStyle(Palette.inkSoft)
            }
            Button(Copy.Lock.allow) { setOn(true) }
                .buttonStyle(PrimaryButtonStyle())
        }
        .panel()
    }

    /// What the lock is doing now: locked with pages left or for a prayer, open (done), briefly open, or off.
    private var statusCard: some View {
        let lock = model.lock
        let on = model.settings.lockEnabled, atPrayers = model.locksAtPrayers
        let held = lock.heldPrayer
        let done = model.isWirdDone
        let brief = lock.progress.inEmergency
        let cream = Palette.onNight
        let pause = locked && lock.progress.inPrayerPause
        let status: (title: String, body: String)
        // Open because today's reading is done: the only state drawn in palm (palm means done).
        var doneOpen = false
        if pause { status = (Copy.Lock.prayerTitle, Copy.Lock.prayerBody) }
        else if let held, let until = lock.held?.end {
            status = (Copy.Lock.heldTitle(held), Copy.Lock.heldBody(until.clock(model.timeZone).arabicDigits))
        }
        else if !on && !atPrayers { status = (Copy.Lock.offTitle, Copy.Lock.offBody) }
        else if lock.access != .approved { status = (Copy.Lock.noAccessTitle, Copy.Lock.noAccessBody) }
        else if lock.chosenCount == 0 { status = (Copy.Lock.noAppsTitle, Copy.Lock.noAppsBody) }
        else if lock.isBriefAtPrayer { status = (Copy.Lock.briefTitle, Copy.Lock.briefBody) }
        else if on && model.inEidQuiet { status = (Copy.Lock.eidTitle, Copy.Lock.eidBody) }
        else if lock.progress.isPausedToday { status = (Copy.Lock.pausedTitle, Copy.Lock.pausedBody) }
        else if !on { status = (Copy.Lock.openTitle, lock.nextPrayer.map(Copy.Lock.untilPrayer) ?? "") }
        else if model.targetToday == 0 { status = (Copy.Lock.openTitle, Copy.Lock.noReadingBody) }
        else if done { status = (Copy.Lock.openTitle, Copy.Lock.openBody); doneOpen = true }
        else if brief { status = (Copy.Lock.briefTitle, Copy.Lock.briefBody) }
        else if locked { status = (Copy.Lock.lockedTitle, Copy.Lock.lockedBody(model.pagesLeftToday)) }
        else { status = (Copy.Lock.offTitle, Copy.Lock.offBody) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                statusTile(locked: locked, doneOpen: doneOpen)
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.title)
                        .font(Typo.display(20)).foregroundStyle(locked ? cream : Palette.ink)
                    // Full cream on the teal: at 92% it measured 4.4:1, under the 4.5 small text needs.
                    Text(status.body)
                        .font(Typo.caption).foregroundStyle(locked ? cream : Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .takesTurns(status.title, at: .leading)
            // The card states what the lock is doing; its on/off switch lives in the settings card below. Beside «مقفلة
            // الآن» it would read as a one-tap way out, and beside «مفتوحة في أيام العيد» as "Eid opening: on". Off,
            // the way back on is this card's one action.
            if !on && !atPrayers && lock.access == .approved && !pause {
                Button(Copy.Lock.turnOn) { setOn(true) }
                    .buttonStyle(PrimaryButtonStyle())
                    .transition(.inTurn)
            }
            if (on || atPrayers) && lock.progress.isPausedToday && !pause {
                Button(Copy.Lock.resumeToday) { model.pauseToday() }
                    .buttonStyle(SecondaryButtonStyle())
                    .transition(.inTurn)
            }
            if held != nil {
                Button(Copy.Notify.logPrayer) {
                    if let slot = model.logHeldPrayer() { VoiceOver.say(Copy.Pause.logged(slot)) }
                }
                    .buttonStyle(PrimaryButtonStyle())
                    .transition(.inTurn)
            } else if locked && !pause {
                SlimProgress(value: model.todayRecord.progress).transition(.inTurn)
                Button(Copy.Reader.keepReading, action: openReader)
                    .buttonStyle(PrimaryButtonStyle())
                    .transition(.inTurn)
            }
        }
        .settlesFirst(held)
        // The mushaf's green, solid: seen through, the cream line and the saffron were too faint by day.
        .panel(tint: locked ? Palette.teal : (doneOpen ? Palette.palmSoft.opacity(0.6) : nil))
    }

    /// The lock's state as a tile beside its words. It is a label, so it is never saffron (saffron is what you press,
    /// and «متابعة القراءة» sits right under it). Locked: a cream padlock in a cream well, the teal card's own light.
    /// Open because the reading is done: filled palm with a dark glyph, like a deed done. Otherwise neutral.
    @ViewBuilder
    private func statusTile(locked: Bool, doneOpen: Bool) -> some View {
        if locked {
            let size: CGFloat = 46, cream = Palette.onNight
            Image(systemName: "lock.fill")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(cream)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(cream.opacity(0.16)))
                .accessibilityHidden(true)
        } else {
            IconTile(symbol: "lock.open.fill", color: doneOpen ? Palette.palm : nil)
        }
    }

    /// The chosen apps (their real icons on a phone; a typical set in the demo).
    private var appsCard: some View {
        let lock = model.lock
        let count = lock.chosenCount
        // How many picks the grid below draws (apps first, then categories, four at most; sites
        // have no icon). The count is said only when some picks aren't drawn.
        let shown = lock.live
            ? min(4, lock.selection.applicationTokens.count) + min(max(0, 4 - lock.selection.applicationTokens.count), lock.selection.categoryTokens.count)
            : min(4, count)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(Copy.Lock.appsTitle).font(Typo.display(17)).foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                // A fact in words, not a soft saffron pill (it read as a button, and the icons
                // under it already show the three of the usual set).
                if count > shown { NoteLine(text: Copy.Lock.chosen(count), size: 13) }
            }
            if shown > 0 {
                // Sites have no icon. Divide the card between just the visible picks.
                let columns = typeSize.isAccessibilitySize ? min(2, shown) : shown
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: columns),
                          spacing: 16) {
                    if lock.live {
                        ForEach(Array(lock.selection.applicationTokens.prefix(4)), id: \.self) { token in
                            LockedApp(locked: lock.shieldsUp) { Label(token).labelStyle(.iconOnly).scaleEffect(1.9) } name: { Label(token).labelStyle(.titleOnly) }
                        }
                        ForEach(Array(lock.selection.categoryTokens.prefix(max(0, 4 - lock.selection.applicationTokens.count))), id: \.self) { token in
                            LockedApp(locked: lock.shieldsUp) { Label(token).labelStyle(.iconOnly).scaleEffect(1.9) } name: { Label(token).labelStyle(.titleOnly) }
                        }
                    } else {
                        let demo = [("demo-app-youtube", "YouTube"), ("demo-app-instagram", "Instagram"),
                                    ("demo-app-tiktok", "TikTok"), ("demo-app-snapchat", "Snapchat")]
                        ForEach(Array(demo.prefix(min(4, count)).enumerated()), id: \.offset) { _, app in
                            LockedApp(locked: lock.shieldsUp) { Image(app.0).resizable() } name: { Text(verbatim: app.1) }
                        }
                    }
                }
            }
            Button {
                if lock.live { picking = true }
            } label: {
                Label(count > 0 ? Copy.Lock.changeApps : Copy.Lock.chooseApps, systemImage: "square.grid.2x2.fill")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(lock.access != .approved)
        }
        .panel()
    }

    /// The quiet things, one row each: five minutes when they're needed (three times a day), the lock at
    /// each prayer, and the reading's lock, last, so it's never the first thing in reach.
    @ViewBuilder private var controlsCard: some View {
        let lock = model.lock
        let atPrayers = model.locksAtPrayers, prayers = lock.access == .approved || atPrayers
        // With both off, the status card's «تفعيل القفل» is the one way on.
        let on = model.settings.lockEnabled || atPrayers
        // It stays while the five minutes run, though it can't be pressed: gone with the press, it left the lock's own
        // switch under the finger.
        let short = (lock.shieldsUp || on && lock.progress.inEmergency) && !lock.progress.inPrayerPause
        if short || on || prayers {
            GroupCard {
                if short {
                    let left = lock.progress.emergencyLeft
                    ListRow(symbol: "timer", title: Copy.Lock.shortTitle, subtitle: Copy.Lock.emergencyLeft(left),
                            stacksAtLargeText: true, controlSpeaks: true) {
                        Button(Copy.Lock.shortMinutes) {
                            if model.lock.shortUnlock() { VoiceOver.say(Copy.Lock.briefTitle) }
                            model.syncLock()
                        }
                            .buttonStyle(SecondaryButtonStyle(height: 44, fullWidth: false))
                            .fixedSize()
                            .disabled(left == 0 || lock.progress.inEmergency)
                            .accessibilityLabel(Copy.Lock.shortButton)
                    }
                    .transition(.inTurn)
                }
                if short && (on || prayers) { RowDivider().transition(.inTurn) }
                if prayers {
                    ListRow(symbol: "clock.fill", title: Copy.Lock.prayersTitle, controlSpeaks: true) {
                        Toggle(Copy.Lock.prayersTitle, isOn: Binding(get: { model.locksAtPrayers }, set: { setPrayers($0) }))
                            .labelsHidden()
                            .toggleStyle(SwitchStyle())
                    }
                }
                if prayers && on { RowDivider().transition(.inTurn) }
                if on {
                    ListRow(symbol: "lock.fill", title: Copy.Lock.enableTitle, controlSpeaks: true) {
                        Toggle(Copy.Lock.enableTitle, isOn: Binding(get: { model.settings.lockEnabled }, set: { setOn($0) }))
                            .labelsHidden()
                            .toggleStyle(SwitchStyle())
                    }
                    .transition(.inTurn)
                }
            }
            .transition(.inTurn)
        }
    }

    // MARK: Actions

    private func setPrayers(_ on: Bool) {
        model.settings.prayerLock = on
        if on, model.lock.chosenCount == 0, model.lock.live { picking = true }
    }

    private func setOn(_ on: Bool) {
        model.settings.lockEnabled = on
        if on {
            Analytics.track(.lockEnabled)
            if model.lock.access != .approved {
                Task {
                    await model.lock.requestAccess()
                    if model.lock.access != .approved { model.settings.lockEnabled = false }
                    else if model.lock.chosenCount == 0 && model.lock.live { picking = true }
                    model.syncLock()
                }
            } else if model.lock.chosenCount == 0, model.lock.live {
                picking = true
            }
        }
        model.syncLock()
    }
}

/// A chosen app: its icon, dimmed while it is locked, and its name under it.
private struct LockedApp<Icon: View, Name: View>: View {
    /// Only while the shield holds (not when the lock is off or today's reading has opened the apps).
    var locked = true
    @ViewBuilder var icon: Icon
    @ViewBuilder var name: Name

    var body: some View {
        let face = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(spacing: 6) {
            icon
                .frame(width: 58, height: 58)
                .clipShape(face)
                // The name under it says which app; the demo's icons would be read as asset names.
                .accessibilityHidden(true)
                .overlay(face.strokeBorder(Color.black.opacity(0.08), lineWidth: 1))
                // Locked, the icon steps back, as iOS dims an app whose time is up. No padlock on its corner: nothing
                // here wears a corner badge, and the card above already says «مقفلة الآن».
                .opacity(locked ? 0.4 : 1)
                .animation(.easeInOut(duration: 0.3), value: locked)
            name
                .font(Typo.small).foregroundStyle(Palette.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

/// The «القفل» tab for whoever hasn't Plus: what the lock does, seen before it is read, and the way to it.
private struct LockOffer: View {
    @Environment(AppModel.self) private var model
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AppsWaiting(short: false).padding(.top, 4)
            RowDivider().padding(.top, 16).padding(.bottom, 8)
            PlusBenefit(symbol: "book.closed.fill", name: Copy.Paywall.apps)
            PlusBenefit(symbol: "clock.fill", name: Copy.Lock.prayersTitle)
            PlusBenefit(symbol: "phone.fill", name: Copy.Lock.stepPoints[0])
            Button(model.store.offersTrial ? Copy.Paywall.freeFor(model.store.trialLength) : Copy.Paywall.seeOptions, action: open)
                .buttonStyle(PrimaryButtonStyle(fill: Palette.lilacButton))
                .padding(.top, 16)
        }
        .panel()
    }
}
#endif
