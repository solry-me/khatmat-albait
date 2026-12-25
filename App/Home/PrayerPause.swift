import SwiftUI
import WirdCore

/// «وقفة للصلاة»: choose how long, the chosen apps lock for that long, then a calm timer: the prayer's
/// house as three cards that fill with colour (`PausePanes`). Only "I've prayed" records the prayer.
/// One button at the bottom: «أنهيتُ صلاتي» while it runs, then the way back.
///
/// Only controls are glass (GLASS.md): the back tile, the length chips and the main button. The
/// length, the steps and the lock are said in words or drawn as content, so nothing here only
/// looks like a button.
struct PrayerPauseFlow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 20
    /// The pause as it started, kept after the model ends it so its end can still be shown.
    @State private var shown: PrayerPause?
    @State private var prayed = ScreenshotMode.screen == "pause-prayed"

    var body: some View {
        let pause = shown ?? model.settings.activePause ?? model.settings.pendingPause
        GeometryReader { geo in
            // One page whatever its height: as tall as the screen, the cards giving way first, and only what still doesn't
            // fit scrolls. (With one layout for each, the way from the choice to the pause could go from the one to the
            // other, the whole page fading through itself.)
            ScrollView {
                // The seconds count only once it runs.
                TimelineView(.animation(minimumInterval: 1, paused: pause == nil)) { _ in
                    page(pause).frame(minHeight: geo.size.height)
                }
                .padding(.horizontal, Metrics.gutter)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .plainPage()        // its painting is a framed picture; nothing for the page to carry on
        .settlesFirst(shown)
        .settlesFirst(prayed)
        .sensoryFeedback(.success, trigger: prayed)
        .goesBack { close(pause) }
        .onAppear {
            minutes = model.settings.pauseMinutes
            shown = model.settings.activePause ?? model.settings.pendingPause
        }
    }

    // MARK: The page

    /// One page, from choosing how long to the prayer logged: the back button, the three cards and the big button stay,
    /// and what is said between them takes turns. (The choice and the pause were two pages that faded through each
    /// other: two titles, two sets of cards at two heights, two buttons.)
    private func page(_ pause: PrayerPause?) -> some View {
        let left = pause.map { model.remainingTime(for: $0) } ?? 0
        let done = pause != nil && (prayed || left <= 0)
        return VStack(alignment: .leading, spacing: 0) {
            PauseHeader(title: title(pause, done: done), subtitle: subtitle(pause)) { close(pause) }
            // The cards and what stands under them as one group, centred between the header and the button.
            VStack(spacing: 0) {
                panes(pause, left: left, done: done)
                ZStack(alignment: .top) {
                    if let pause {
                        running(pause, left: left, done: done).padding(.top, 18).transition(.inTurn)
                    } else {
                        setup.padding(.top, 24).transition(.inTurn)
                    }
                }
            }
            // On an SE the cards give way, so the group never touches the title or the button.
            .padding(.vertical, 16)
            .frame(maxHeight: .infinity)
            foot(pause)
        }
        .padding(.bottom, 12)
    }

    private func title(_ pause: PrayerPause?, done: Bool) -> String {
        guard pause != nil else { return Copy.Pause.title }
        return prayed ? Copy.Home.accepted : done ? Copy.Pause.ended : Copy.Pause.activeTitle
    }

    private func subtitle(_ pause: PrayerPause?) -> String {
        guard let pause else { return Copy.Pause.subtitle(model.currentPrayer) }
        if prayed { return Copy.Pause.logged(pause.slot) }
        let title = Copy.Pause.subtitle(pause.slot)
        guard let day = pause.day, day != model.prayerDay else { return title }
        let date = ArabicDate.weekdayAndHijri(model.hijri.date(for: day), gregorian: day.startDate(in: model.timeZone), tz: model.timeZone)
        return Copy.Pause.dated(title, date: date)
    }

    /// The three steps: grey, with the minutes each will take, until the pause begins; then filled as far as the time has
    /// come. A timer can't know anyone made wudu, so nothing is ticked: the cards only join into the whole house once the
    /// prayer is confirmed.
    private func panes(_ pause: PrayerPause?, left: TimeInterval, done: Bool) -> PausePanes {
        guard let pause else {
            return PausePanes(slot: model.currentPrayer, filled: [0, 0, 0], minutes: PausePanes.minutes(of: minutes),
                              doorOpen: model.isWirdDone, lights: model.litWindows)
        }
        let total = max(1, pause.end.timeIntervalSince(pause.start))
        let steps = PausePanes.minutes(of: Int((total / 60).rounded()))
        let filled = done ? [1, 1, 1] : PausePanes.filled(elapsed: total - left, minutes: steps)
        return PausePanes(slot: pause.slot, filled: filled, minutes: steps,
                          current: done ? nil : filled.firstIndex { $0 < 1 } ?? 2,
                          whole: prayed, doorOpen: model.isWirdDone, lights: model.litWindows)
    }

    /// One button, always in the same place at the bottom. «أنهيت صلاتي» is the screen's action, so it's the raised one
    /// (after Sukoon's «I've prayed»); the clock above is a display. It stays after the time runs out (praying can take
    /// longer than the pause); once the prayer is ticked, going home is a quiet flat button.
    @ViewBuilder private func foot(_ pause: PrayerPause?) -> some View {
        if prayed {
            Button(Copy.Reader.backHome) { close(pause) }
                .buttonStyle(SecondaryButtonStyle())
                .transition(.inTurn)
        } else {
            // The lock, if any, is said in the note above; no tick on «أنهيتُ صلاتي»: it comes once that is pressed.
            let words = pause == nil ? Copy.Pause.begin : Copy.Pause.finish
            Button { if let pause { confirm(pause) } else { begin() } } label: {
                Text(words).takesTurns(words)
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityLabel(words)
            .transition(.inTurn)
        }
    }

    // MARK: What the buttons do

    private func begin() {
        // Both inside: begun a moment before, the pause had changed the page before anything could move.
        withAnimation(.spring(response: 0.45)) {
            model.startPause(minutes: minutes)
            shown = model.settings.activePause
        }
    }

    /// Only this ticks the prayer.
    private func confirm(_ pause: PrayerPause) {
        withAnimation(.spring(response: 0.45)) {
            model.confirmPrayer(of: pause)
            prayed = true
        }
        // Only once it's confirmed: at the end of the time the phone stays silent, someone may still be praying.
        VoiceOver.say(Copy.Pause.logged(pause.slot))
    }

    private func close(_ pause: PrayerPause?) {
        if let pause { model.dismissConfirmation(of: pause) }
        dismiss()
    }

    // MARK: Before it begins

    /// The length, where the time will run, and what the lock will do.
    private var setup: some View {
        let lock = model.lock
        let locks = lock.canPausePrayer
        return VStack(spacing: 24) {
            VStack(spacing: 14) {
                Text(Copy.Pause.howLong).font(Typo.display(22)).foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                // One glass group, so the stain slides between the chips (GLASS.md).
                GlassGroup(spacing: 8) {
                    let durations = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: 8))
                        : AnyLayout(HStackLayout(spacing: 8))
                    durations {
                        ForEach([15, 20, 30, 45], id: \.self) { m in
                            Button { withAnimation(.spring(response: 0.3)) { minutes = m } } label: {
                                Text(Copy.Pause.minutes(m)).font(Typo.ui(14, .bold))
                            }
                            .buttonStyle(ChoiceChipStyle(on: m == minutes))
                        }
                    }
                }
            }
            // A fact, said in words, as the running pause says it. The lock is softened ink, not
            // palm, because palm means done and a lock is not a deed done. Only once there is a lock: the
            // App Store build said one was off that it doesn't have (App Review 2.1, 25 Dec 2026).
            if FeatureFlags.lock {
                HStack(spacing: 6) {
                    Image(systemName: locks ? "lock.fill" : "lock.open")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.inkSoft)
                        .accessibilityHidden(true)
                    Text(locks ? Copy.Pause.locksNote(lock.chosenCount) : Copy.Pause.noLockNote)
                        .font(Typo.caption).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: While it runs

    /// The time left and the lock's status.
    private func running(_ pause: PrayerPause, left: TimeInterval, done: Bool) -> some View {
        VStack(spacing: 18) {
            timer(pause, left: left, done: done)
            if model.lock.holds(pause) { status(done: done) }
        }
    }

    /// The time left (display only). Prayed: the palm tick (done) where it was.
    @ViewBuilder private func timer(_ pause: PrayerPause, left: TimeInterval, done: Bool) -> some View {
        if prayed {
            Image(systemName: "checkmark")
                .font(.system(size: 52, weight: .heavy))
                .foregroundStyle(Palette.palmDeep)
                .frame(height: 84)
                .transition(.inTurn.combined(with: .scale(scale: 0.6)))
                .accessibilityLabel(Copy.Pause.logged(pause.slot))
        } else {
            // Run out, the clock gives its place to the question the button under it answers. The clock
            // still holds the room, or the cards jumped down the page as the time ended. (Not «٠:٠٠»:
            // an Arabic zero is a dot, and four of them say nothing.)
            let time = clock(max(0, left))
            ViewThatFits(in: .horizontal) {
                ForEach([88, 64, 44] as [CGFloat], id: \.self) { size in
                    Text(time).font(Typo.display(size)).monospacedDigit().fixedSize()
                }
            }
            .foregroundStyle(Palette.ink)
            .contentTransition(.numericText(countsDown: true))
            .animation(.default, value: time)
            // After that, so it goes at once: with the last second it faded out under the question.
            .opacity(done ? 0 : 1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Copy.Pause.untilEnd)
            .accessibilityValue(Copy.Pause.spokenLeft(left))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityHidden(done)
            .overlay {
                if done { question(pause) }
            }
            // Already the largest thing here: grown with the text it squeezed the cards under it.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            // Baloo's line box stands taller than its numerals.
            .padding(.vertical, -14)
            .transition(.inTurn)
        }
    }

    /// The other answer stands under the question. It can come a little after it, so its place is kept.
    /// (Under the main button, it pushed that one up from under the finger.)
    private func question(_ pause: PrayerPause) -> some View {
        let asks = model.settings.pendingPause == pause
        return VStack(spacing: 0) {
            Text(Copy.Pause.askPrayed).font(Typo.display(30)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Button(Copy.Pause.dismissConfirmation) { close(pause) }
                .buttonStyle(QuietButtonStyle())
                .opacity(asks ? 1 : 0)
                .disabled(!asks)
                .accessibilityHidden(!asks)
        }
        .fixedSize()
    }

    /// Status, with a lock: a plain line, not a pill, so nothing beside the one button looks
    /// pressable. Palm once the apps are open again.
    private func status(done: Bool) -> some View {
        let open = !model.lock.shieldsUp
        // After the pause the day's lock may still hold them: say why.
        let text = open ? Copy.Pause.appsOpen
            : (done ? Copy.Pause.lockedUntilReading : Copy.Pause.locked(model.lock.chosenCount))
        return HStack(spacing: 6) {
            Image(systemName: open ? "lock.open.fill" : "lock.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(open ? Palette.palmDeep : Palette.inkSoft)
                .accessibilityHidden(true)
            Text(text).font(Typo.caption).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .takesTurns(text)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60).arabicDigits
    }
}

/// Back button, title and subtitle. No icon beside them: a lone glyph in a header reads as a button.
private struct PauseHeader: View {
    let title: String
    let subtitle: String
    var close: () -> Void

    var body: some View {
        ScreenHeader(title: title, subtitle: subtitle, tile: .back(close))
            .padding(.top, 12)
    }
}
