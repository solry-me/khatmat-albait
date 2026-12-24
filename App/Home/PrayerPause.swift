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

    var body: some View {
        Group {
            if let pause = shown ?? model.settings.activePause ?? model.settings.pendingPause {
                PauseRunning(pause: pause, close: {
                    model.dismissConfirmation(of: pause)
                    dismiss()
                })
            } else {
                setup.scrollIfTooTall()
                    .goesBack { dismiss() }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .plainPage()        // its painting is a framed picture; nothing for the page to carry on
        .settlesFirst(shown)
        .onAppear {
            minutes = model.settings.pauseMinutes
            shown = model.settings.activePause ?? model.settings.pendingPause
        }
    }

    /// The same page as the pause itself: the three cards where they will stay, still grey, with the
    /// minutes each will take; the length where the time will run; one button at the foot.
    private var setup: some View {
        let lock = model.lock
        let locks = FeatureFlags.lock && lock.canPausePrayer
        return VStack(spacing: 0) {
            PauseHeader(title: Copy.Pause.title, subtitle: Copy.Pause.subtitle(model.currentPrayer), close: { dismiss() })
            VStack(spacing: 24) {
                PausePanes(slot: model.currentPrayer, filled: [0, 0, 0], minutes: PausePanes.minutes(of: minutes),
                           doorOpen: model.isWirdDone, lights: model.litWindows)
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
                // palm, because palm means done and a lock is not a deed done.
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
            .padding(.vertical, 16)
            .frame(maxHeight: .infinity)
            Button {
                model.startPause(minutes: minutes)
                withAnimation(.spring(response: 0.45)) { shown = model.settings.activePause }
            } label: {
                Text(Copy.Pause.begin)       // the lock, if any, is said in the note above
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.bottom, 12)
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

/// The pause running: the three cards filling with colour, the time left under them and the lock's
/// status, centred; "I've prayed" at the bottom, still there after the time is up. Once it's pressed
/// the cards become one house and the way back takes its place. Only confirmation ticks the prayer.
private struct PauseRunning: View {
    @Environment(AppModel.self) private var model
    let pause: PrayerPause
    var close: () -> Void
    @State private var prayed = ScreenshotMode.screen == "pause-prayed"

    var body: some View {
        TimelineView(.animation(minimumInterval: 1)) { _ in
            let total = max(1, pause.end.timeIntervalSince(pause.start))
            let left = model.remainingTime(for: pause)
            let done = prayed || left <= 0
            VStack(alignment: .leading, spacing: 0) {
                PauseHeader(title: prayed ? Copy.Home.accepted : done ? Copy.Pause.ended : Copy.Pause.activeTitle,
                            subtitle: prayed ? Copy.Pause.logged(pause.slot) : subtitle,
                            close: close)
                // The cards, the clock and the status as one group, centred between the header and the
                // button.
                VStack(spacing: 18) {
                    panes(elapsed: total - left, done: done)
                    timer(left: left, done: done)
                    if pause.locks { status(done: done) }
                }
                // On an SE the cards give way, so the group never touches the title or the button.
                .padding(.vertical, 16)
                .frame(maxHeight: .infinity)
                // One button, always in the same place at the bottom. «أنهيت صلاتي» is the screen's
                // action, so it's the raised one (after Sukoon's «I've prayed»); the clock above is a
                // display. It stays after the time runs out (praying can take longer than the
                // pause); once the prayer is ticked, going home is a quiet flat button.
                if prayed {
                    Button(Copy.Reader.backHome, action: close)
                        .buttonStyle(SecondaryButtonStyle())
                } else {
                    Button {
                        model.confirmPrayer(of: pause)
                        withAnimation(.spring(response: 0.45)) { prayed = true }
                        // Only once it's confirmed: at the end of the time the phone stays silent, someone
                        // may still be praying.
                        VoiceOver.say(Copy.Pause.logged(pause.slot))
                    } label: {
                        Text(Copy.Pause.finish)      // no tick: it comes once this is pressed
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(.bottom, 12)
            .scrollIfTooTall()
        }
        .settlesFirst(prayed)
        .sensoryFeedback(.success, trigger: prayed)
        .goesBack(close)
    }

    private var subtitle: String {
        let title = Copy.Pause.subtitle(pause.slot)
        guard let day = pause.day, day != model.prayerDay else { return title }
        let date = ArabicDate.weekdayAndHijri(model.hijri.date(for: day), gregorian: day.startDate(in: model.timeZone), tz: model.timeZone)
        return Copy.Pause.dated(title, date: date)
    }

    /// The three steps, filled as far as the time has come. A timer can't know anyone made wudu, so
    /// nothing is ticked: the cards only join into the whole house once the prayer is confirmed.
    private func panes(elapsed: TimeInterval, done: Bool) -> some View {
        let minutes = PausePanes.minutes(of: Int((pause.end.timeIntervalSince(pause.start) / 60).rounded()))
        let filled = done ? [1, 1, 1] : PausePanes.filled(elapsed: elapsed, minutes: minutes)
        return PausePanes(slot: pause.slot, filled: filled, minutes: minutes,
                          current: done ? nil : filled.firstIndex { $0 < 1 } ?? 2,
                          whole: prayed, doorOpen: model.isWirdDone, lights: model.litWindows)
    }

    /// The time left (display only). Prayed: the palm tick (done) where it was.
    @ViewBuilder private func timer(left: TimeInterval, done: Bool) -> some View {
        if prayed {
            Image(systemName: "checkmark")
                .font(.system(size: 52, weight: .heavy))
                .foregroundStyle(Palette.palmDeep)
                .frame(height: 84)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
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
            .opacity(done ? 0 : 1)
            .contentTransition(.numericText(countsDown: true))
            .animation(.default, value: time)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Copy.Pause.untilEnd)
            .accessibilityValue(Copy.Pause.spokenLeft(left))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityHidden(done)
            .overlay {
                if done {
                    // The other answer stands under the question. It can come a little after it, so its place is kept.
                    // (Under the main button, it pushed that one up from under the finger.)
                    let asks = model.settings.pendingPause == pause
                    VStack(spacing: 0) {
                        Text(Copy.Pause.askPrayed).font(Typo.display(30)).foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                        Button(Copy.Pause.dismissConfirmation, action: close)
                            .buttonStyle(QuietButtonStyle())
                            .opacity(asks ? 1 : 0)
                            .disabled(!asks)
                            .accessibilityHidden(!asks)
                    }
                    .fixedSize()
                }
            }
            // Already the largest thing here: grown with the text it squeezed the cards under it.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            // Baloo's line box stands taller than its numerals.
            .padding(.vertical, -14)
            .transition(.opacity)
        }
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
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60).arabicDigits
    }
}
