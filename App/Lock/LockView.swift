import FamilyControls
import SwiftUI
import WirdCore

/// «القفل»: the apps you chose stay locked each day until today's reading is done.
/// Top to bottom: what the lock is doing right now (with today's pages and the way to the mushaf),
/// the chosen apps, the short unlock, and when the lock starts each day. Before Screen Time access
/// is granted, a card explains it first (Apple asks twice).
struct LockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    var openReader: () -> Void
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var paywall = false

    var body: some View {
        let lock = model.lock
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: Copy.Lock.title)
                    .padding(.top, 8)

                if lock.access != .approved { accessCard }
                statusCard
                appsCard
                if lock.shieldsUp && !lock.progress.inPrayerPause { shortUnlockCard }
                resetCard

                // Straight on the sky wash, so softened ink (GLASS.md): grey ink3 sinks into the
                // deeper foot of the day wash.
                Text(Copy.Lock.privacy)
                    .font(Typo.small).foregroundStyle(Palette.inkSoft)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .plainPage()
        .familyActivityPicker(isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            if open { draft = lock.selection; return }
            if !lock.choose(draft, premium: model.isPremium) { paywall = true }
            model.syncLock()
        }
        .sheet(isPresented: $paywall) { PaywallView().paperSheet() }
        // Like Home and the family's house, the page follows the hour: after Maghrib it turns to
        // the night theme (it stayed on the noon sky and cream cards at Isha).
        .environment(\.colorScheme, model.skyPhase(system: systemScheme).isDark ? .dark : .light)
    }

    // MARK: Cards

    /// Before Screen Time access: what it's for, and that Apple asks twice.
    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // Neutral: the saffron button under it is the one thing to press here.
                IconTile(symbol: "hand.raised.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Lock.accessTitle).font(Typo.title).foregroundStyle(Palette.ink)
                    Text(Copy.Lock.accessBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let error = model.lock.lastError {
                Text(error).font(Typo.caption).foregroundStyle(Palette.red)
            }
            Button(Copy.Lock.allow) { setOn(true) }
                .buttonStyle(PrimaryButtonStyle(height: 50, radius: 18))
        }
        .sticker(padding: 16, radius: Metrics.cardRadius, lift: 4)
    }

    /// What the lock is doing now: locked with pages left, open (done), briefly open, or off.
    private var statusCard: some View {
        let lock = model.lock
        let on = model.settings.lockEnabled
        let done = model.isWirdDone
        let brief = lock.progress.inEmergency
        let cream = Color(hex: 0xFFF6E3)
        let locked = lock.shieldsUp
        let pause = locked && lock.progress.inPrayerPause
        let status: (title: String, body: String)
        // Open because today's reading is done: the only state drawn in palm (palm means done).
        var doneOpen = false
        if pause { status = (Copy.Lock.prayerTitle, Copy.Lock.prayerBody) }
        else if !on { status = (Copy.Lock.offTitle, Copy.Lock.offBody) }
        else if lock.access != .approved { status = (Copy.Lock.noAccessTitle, Copy.Lock.noAccessBody) }
        else if lock.chosenCount == 0 { status = (Copy.Lock.noAppsTitle, Copy.Lock.noAppsBody) }
        else if lock.progress.isPausedToday { status = (Copy.Lock.pausedTitle, Copy.Lock.pausedBody) }
        else if model.targetToday == 0 { status = (Copy.Lock.openTitle, Copy.Lock.noReadingBody) }
        else if done { status = (Copy.Lock.openTitle, Copy.Lock.openBody); doneOpen = true }
        else if brief { status = (Copy.Lock.briefTitle, Copy.Lock.briefBody) }
        else if locked { status = (Copy.Lock.lockedTitle, Copy.Lock.lockedBody(model.pagesLeftToday)) }
        else { status = (Copy.Lock.offTitle, Copy.Lock.offBody) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                statusTile(locked: locked, doneOpen: doneOpen, cream: cream)
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.title)
                        .font(Typo.display(20)).foregroundStyle(locked ? cream : Palette.ink)
                    // Full cream on the teal: at 92% it measured 4.4:1, under the 4.5 small text needs.
                    Text(status.body)
                        .font(Typo.caption).foregroundStyle(locked ? cream : Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle(Copy.Lock.tab, isOn: Binding(get: { model.settings.lockEnabled }, set: { setOn($0) }))
                    .toggleStyle(SwitchStyle(edgeOnColour: locked ? cream : nil))
            }
            if on && lock.progress.isPausedToday && !pause {
                Button(Copy.Lock.resumeToday) { model.pauseToday() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            if locked && !pause {
                SlimProgress(value: model.todayRecord.progress)
                Button(Copy.Reader.keepReading, action: openReader)
                    .buttonStyle(PrimaryButtonStyle(height: 50, radius: 18))
            }
        }
        .padding(16)
        .frosted(tint: locked ? Palette.teal.opacity(0.82) : (doneOpen ? Palette.palmSoft.opacity(0.6) : nil))
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: locked)
    }

    /// The lock's state as a tile beside its words. It is a label, so it is never saffron (saffron
    /// is what you press, and «متابعة القراءة» sits right under it). Locked: a cream padlock in a
    /// cream well, the teal card's own light. Open because the reading is done: filled palm with a
    /// dark glyph, like a deed done. Otherwise neutral. (Soft palm and plaster fills carried the
    /// black accent glyph, which vanished on their dark night shades.)
    @ViewBuilder
    private func statusTile(locked: Bool, doneOpen: Bool, cream: Color) -> some View {
        if locked {
            let size: CGFloat = 46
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
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Lock.appsTitle).font(Typo.title).foregroundStyle(Palette.ink)
                    Text(Copy.Lock.callsNote).font(Typo.small).foregroundStyle(Palette.ink2)
                }
                Spacer()
                // A fact in words, not a soft saffron pill (it read as a button, and the icons
                // under it already show the three of the usual set).
                if count > shown { NoteLine(text: Copy.Lock.chosen(count), size: 13) }
            }
            if shown > 0 {
                // Sites have no icon. Divide the shelf between just the visible picks.
                let columns = typeSize.isAccessibilitySize ? min(2, shown) : shown
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: columns),
                          spacing: 18) {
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
                // The apps wait together on one shelf, a quiet well the width of the card: three
                // icons floating loose on white read as scattered, and a white icon (YouTube) had
                // no edge (owner, 21 Dec 2026: "make this look better").
                .padding(.vertical, 18)
                .padding(.horizontal, 8)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.well))
            }
            Button {
                if lock.live { picking = true }
            } label: {
                Label(count > 0 ? Copy.Lock.changeApps : Copy.Lock.chooseApps, systemImage: "square.grid.2x2.fill")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(lock.access != .approved)
            if !model.isPremium {
                Text(Copy.Lock.freeLimit(LockController.freeLimit))
                    .font(Typo.small).foregroundStyle(Palette.ink2)
            }
        }
        .sticker(padding: 16, radius: Metrics.cardRadius, lift: 4)
    }

    /// Five minutes when it's needed, twice a day (three with Plus).
    private var shortUnlockCard: some View {
        let left = model.lock.progress.emergencyLeft
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: "timer")
                Text(Copy.Lock.emergencyLeft(left)).font(Typo.caption).foregroundStyle(Palette.ink2)
                Spacer()
            }
            Button(Copy.Lock.shortButton) { model.lock.shortUnlock(); model.syncLock() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(left == 0 || model.lock.progress.inEmergency)
        }
        .sticker(padding: 16, radius: Metrics.cardRadius, lift: 4)
    }

    /// When the lock starts again each day.
    private var resetCard: some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: "clock.arrow.circlepath")
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Lock.resetTitle).font(Typo.title).foregroundStyle(Palette.ink)
                    Text(Copy.Lock.resetBody).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
            }
            Segments(options: [(AppSettings.ResetRule.afterFajr, Copy.Settings.resetAfterFajr),
                               (.midnight, Copy.Settings.resetMidnight)],
                     selection: $model.settings.resetRule)
            // «إيقاف اليوم» lives in Settings only: here it sat under the lock's own switch,
            // looked the same and read as "stop the lock today", while it pauses the reading
            // day (r29). The short opening card above is the way out for a moment.
        }
        .sticker(padding: 16, radius: Metrics.cardRadius, lift: 4)
    }

    // MARK: Actions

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

/// A chosen app on the shelf: its icon, raised a little off the well, and its name under it. While
/// the shield holds a small padlock stands before the name, the way iOS marks an app Screen Time
/// limits (a glyph before its name), not a badge stuck on the icon's corner.
private struct LockedApp<Icon: View, Name: View>: View {
    /// The padlock shows only while the shield holds (not when the lock is off or today's reading
    /// has opened the apps).
    var locked = true
    @ViewBuilder var icon: Icon
    @ViewBuilder var name: Name

    var body: some View {
        let face = RoundedRectangle(cornerRadius: 15, style: .continuous)
        VStack(spacing: 9) {
            icon
                .frame(width: 60, height: 60)
                .clipShape(face)
                // The name under it says which app; the demo's icons would be read as asset names.
                .accessibilityHidden(true)
                .overlay(face.strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5))
                .shadow(color: Color(hex: 0x3A2A12).opacity(0.18), radius: 6, y: 3)
            HStack(spacing: 4) {
                if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                        // The status card above already says the apps are locked.
                        .accessibilityHidden(true)
                }
                name
            }
            .font(Typo.small).foregroundStyle(Palette.ink2)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}
