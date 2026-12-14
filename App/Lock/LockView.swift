import FamilyControls
import SwiftUI
import WirdCore

/// «القفل»: the apps you chose stay locked each day until today's reading is done.
/// Top to bottom: what the lock is doing right now (with today's pages and the way to the mushaf),
/// the chosen apps, the short unlock, and when the lock starts each day. Before Screen Time access
/// is granted, a card explains it first (Apple asks twice).
struct LockView: View {
    @Environment(AppModel.self) private var model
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

                Text(Copy.Lock.privacy)
                    .font(Typo.small).foregroundStyle(Palette.ink3)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(Palette.paper.ignoresSafeArea())
        .familyActivityPicker(isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            if open { draft = lock.selection; return }
            if !lock.choose(draft, premium: model.isPremium) { paywall = true }
            model.syncLock()
        }
        .sheet(isPresented: $paywall) { PaywallView().paperSheet(Palette.night) }
    }

    // MARK: Cards

    /// Before Screen Time access: what it's for, and that Apple asks twice.
    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: "hand.raised.fill", color: Palette.saffron)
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
        if pause { status = (Copy.Lock.prayerTitle, Copy.Lock.prayerBody) }
        else if !on { status = (Copy.Lock.offTitle, Copy.Lock.offBody) }
        else if lock.access != .approved { status = (Copy.Lock.noAccessTitle, Copy.Lock.noAccessBody) }
        else if lock.chosenCount == 0 { status = (Copy.Lock.noAppsTitle, Copy.Lock.noAppsBody) }
        else if lock.progress.isPausedToday { status = (Copy.Lock.pausedTitle, Copy.Lock.pausedBody) }
        else if model.targetToday == 0 { status = (Copy.Lock.openTitle, Copy.Lock.noReadingBody) }
        else if done { status = (Copy.Lock.openTitle, Copy.Lock.openBody) }
        else if brief { status = (Copy.Lock.briefTitle, Copy.Lock.briefBody) }
        else if locked { status = (Copy.Lock.lockedTitle, Copy.Lock.lockedBody(model.pagesLeftToday)) }
        else { status = (Copy.Lock.offTitle, Copy.Lock.offBody) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconTile(symbol: locked ? "lock.fill" : "lock.open.fill",
                         color: locked ? Palette.saffron : (on ? Palette.palmSoft : Palette.plaster))
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.title)
                        .font(Typo.display(20)).foregroundStyle(locked ? cream : Palette.ink)
                    Text(status.body)
                        .font(Typo.caption).foregroundStyle(locked ? cream.opacity(0.8) : Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle(Copy.Lock.title, isOn: Binding(get: { model.settings.lockEnabled }, set: { setOn($0) }))
                    .labelsHidden()
                    .tint(Palette.palm)       // every switch in the app: palm when on
            }
            if on && lock.progress.isPausedToday && !pause {
                Button(Copy.Lock.resumeToday) { model.pauseToday() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            if locked && !pause {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(cream.opacity(0.18))
                        Capsule().fill(Palette.saffron)
                            .frame(width: model.todayRecord.progress > 0 ? max(10, g.size.width * model.todayRecord.progress) : 0)
                    }
                }
                .frame(height: 8)
                Button(Copy.Reader.keepReading, action: openReader)
                    .buttonStyle(PrimaryButtonStyle(height: 50, radius: 18))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .fill(locked ? Palette.teal : (on && done ? Palette.palmSoft : Palette.card)))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).strokeBorder(Palette.edge, lineWidth: 2))
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: locked)
    }

    /// The chosen apps (their real icons on a phone; a typical set in the demo).
    private var appsCard: some View {
        let lock = model.lock
        let count = lock.chosenCount
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Lock.appsTitle).font(Typo.title).foregroundStyle(Palette.ink)
                    Text(Copy.Lock.callsNote).font(Typo.small).foregroundStyle(Palette.ink2)
                }
                Spacer()
                if count > 0 { Badge(text: Copy.Lock.chosen(count)) }
            }
            if count > 0 {
                HStack(spacing: 12) {
                    if lock.live {
                        ForEach(Array(lock.selection.applicationTokens.prefix(4)), id: \.self) { token in
                            Label(token).labelStyle(.iconOnly).scaleEffect(1.7).frame(width: 56, height: 56)
                        }
                        ForEach(Array(lock.selection.categoryTokens.prefix(max(0, 4 - lock.selection.applicationTokens.count))), id: \.self) { token in
                            Label(token).labelStyle(.iconOnly).scaleEffect(1.7).frame(width: 56, height: 56)
                        }
                    } else {
                        // Screenshot demo: stand-ins for a typical choice.
                        let symbols = ["play.rectangle.fill", "camera.fill", "music.note"]
                        let colors = [Palette.red, Palette.blue, Palette.lilac]
                        ForEach(0..<3, id: \.self) { i in
                            IconTile(symbol: symbols[i], color: colors[i], size: 56)
                        }
                    }
                    Spacer(minLength: 0)
                }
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
                    .font(Typo.small).foregroundStyle(Palette.ink3)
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
            Picker(Copy.Lock.resetTitle, selection: $model.settings.resetRule) {
                Text(Copy.Settings.resetAfterFajr).tag(AppSettings.ResetRule.afterFajr)
                Text(Copy.Settings.resetMidnight).tag(AppSettings.ResetRule.midnight)
            }
            .pickerStyle(.segmented)
            Toggle(isOn: Binding(get: { model.state.pausedDays.contains(model.today) }, set: { _ in model.pauseToday() })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Settings.pauseToday).font(Typo.bodyBold).foregroundStyle(Palette.ink)
                    Text(Copy.Settings.pauseHint).font(Typo.small).foregroundStyle(Palette.ink2)
                }
            }
            .tint(Palette.palm)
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
