import SwiftUI
import WirdCore

/// «وقفة للصلاة»: choose how long, the chosen apps lock for that long, then a calm timer with three
/// quiet steps. Only "I've prayed" records the prayer.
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
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .plainPage()        // its painting is a framed picture; nothing for the page to carry on
        .onAppear {
            minutes = model.settings.pauseMinutes
            shown = model.settings.activePause ?? model.settings.pendingPause
        }
    }

    /// The same page as the pause itself: the prayer's picture where it will stay, the length where the
    /// time will run, one button at the foot. Starting it changes the words, not the place. (It was a
    /// card and a button held at the top of an empty page.)
    private var setup: some View {
        let lock = model.lock
        let locks = FeatureFlags.lock && lock.canPausePrayer
        return VStack(spacing: 0) {
            PauseHeader(title: Copy.Pause.title, subtitle: Copy.Pause.subtitle(model.currentPrayer), close: { dismiss() })
            VStack(spacing: 24) {
                PausePicture(slot: model.currentPrayer, doorOpen: model.isWirdDone, lights: model.litVents)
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

/// The pause running: the prayer's sky in its frame, the time left under it, the three steps and
/// the lock status, centred; "I've prayed" at the bottom, still there after the time is up. Once
/// it's pressed, the way back takes its place. Only confirmation ticks the prayer.
private struct PauseRunning: View {
    @Environment(AppModel.self) private var model
    let pause: PrayerPause
    var close: () -> Void
    @State private var prayed = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1)) { _ in
            let total = max(1, pause.end.timeIntervalSince(pause.start))
            let left = model.remainingTime(for: pause)
            let done = prayed || left <= 0
            VStack(alignment: .leading, spacing: 0) {
                PauseHeader(title: prayed ? Copy.Home.accepted : done ? Copy.Pause.ended : Copy.Pause.activeTitle,
                            subtitle: prayed ? Copy.Pause.logged(pause.slot) : subtitle,
                            close: close)
                // The clock, steps and status as one group, centred between the header and the button.
                // Timeout leaves the prayer step unticked.
                VStack(spacing: 20) {
                    timer(left: left, done: done)
                    steps(elapsed: prayed ? .infinity : total - left)
                    if pause.locks { status(done: done) }
                }
                // On an SE the picture gives way, so the group never touches the title or the button.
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
                    } label: {
                        Text(Copy.Pause.finish)      // no tick: it comes once this is pressed
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    if model.settings.pendingPause == pause {
                        Button(Copy.Pause.dismissConfirmation, action: close)
                            .buttonStyle(QuietButtonStyle())
                    }
                }
            }
            .padding(.bottom, 12)
            .scrollIfTooTall()
        }
        .sensoryFeedback(.success, trigger: prayed)
    }

    private var subtitle: String {
        let title = Copy.Pause.subtitle(pause.slot)
        guard let day = pause.day, day != model.prayerDay else { return title }
        let date = ArabicDate.weekdayAndHijri(model.hijri.date(for: day), gregorian: day.startDate(in: model.timeZone), tz: model.timeZone)
        return Copy.Pause.dated(title, date: date)
    }

    /// The picture and the countdown (display only): as wide as the page allows, less on short phones.
    private func timer(left: TimeInterval, done: Bool) -> some View {
        PauseClock(slot: pause.slot, time: clock(left), done: done, prayed: prayed,
                   doorOpen: model.isWirdDone, lights: model.litVents)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(done ? (prayed ? Copy.Pause.logged(pause.slot) : Copy.Pause.ended) : "\(Copy.Pause.untilEnd) \(clock(left))")
    }

    /// The three steps as one quiet line of words, in order: «هدوء ‹ وضوء ‹ صلاة». They were three
    /// capsules with number dots, after Sukoon's, but capsules read as buttons, and only the clock
    /// moves them (r27 review). The step of now is full ink and a size up; the others recede. A
    /// timer can't know anyone made wudu, so nothing is done until «أنهيت صلاتي» (elapsed =
    /// infinity) puts iOS's bare palm check before each word.
    private func steps(elapsed: TimeInterval) -> some View {
        let finished = elapsed.isInfinite
        let current = finished ? 3 : (elapsed < 60 ? 0 : (elapsed < 5 * 60 ? 1 : 2))
        return ViewThatFits(in: .horizontal) {
            stepLine(current: current, finished: finished, axis: .horizontal)
            stepLine(current: current, finished: finished, axis: .vertical)    // the largest text
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Pause.steps.joined(separator: "، "))
        // The step of now only differs to the eye; VoiceOver says which it is.
        .accessibilityValue(finished ? "" : Copy.Pause.stepNow(Copy.Pause.steps[current]))
    }

    private func stepLine(current: Int, finished: Bool, axis: Axis) -> some View {
        let layout = axis == .horizontal ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 6))
        return layout {
            ForEach(0..<3, id: \.self) { i in
                if i > 0 && axis == .horizontal {
                    // A middle dot, not a chevron: the chevron is the app's sign for "opens
                    // something", and the steps turned into links again (r29). Order is the
                    // reading order; the step of now is the larger word.
                    Text(verbatim: "·").font(Typo.ui(15, .bold)).foregroundStyle(Palette.inkSoft)
                        .accessibilityHidden(true)
                }
                HStack(spacing: 5) {
                    if finished { ListCheck(kind: .done, size: 13) }
                    Text(Copy.Pause.steps[i])
                        .font(i == current ? Typo.ui(19, .bold) : Typo.ui(15, .regular))
                        .foregroundStyle(i == current || finished ? Palette.ink : Palette.inkSoft)
                        .fixedSize()
                }
            }
        }
        .animation(.easeOut(duration: 0.3), value: current)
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

/// The prayer's sky in its frame: Home's own house painting at the moment the prayer's time began
/// (SkyMoment.still), the same frame, sun and moon, so the card and Home match exactly then. Nothing
/// lies over the painting. The time used to sit on a dark plate in its middle, which hid the house and
/// the sun (and a number over a picture is what the owner disliked on 8 Dec 2026), under a veil whose
/// edge looked like a stain on the walls.
private struct PausePicture: View {
    let slot: PrayerSlot?
    /// Today's reading is done, so the house's door is open, as on Home.
    var doorOpen = false
    /// The vents lit so far today, as on Home (at Isha, the same house as Home's).
    var lights: Int? = nil

    private var frame: SkyFrame { slot.flatMap { SkyFrame(rawValue: $0.rawValue) } ?? .dhuhr }

    var body: some View {
        GeometryReader { g in
            // The square painting, bottom-aligned: the frame gives up only the top of its sky.
            SkyPainting(moment: .still(frame), size: g.size, doorOpen: doorOpen, lights: lights)
                .frame(width: g.size.width, height: g.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .aspectRatio(1.2, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .modifier(CardShadow())
        // As wide as the page where there's height for it. On a short phone, or beside large text, the
        // page fits with a smaller picture (`scrollIfTooTall` asks for ideal heights) before it scrolls.
        .frame(idealHeight: 200)
        .accessibilityHidden(true)
    }
}

/// The picture and, on the page under it, the time left.
private struct PauseClock: View {
    let slot: PrayerSlot?
    let time: String
    let done: Bool
    let prayed: Bool
    var doorOpen = false
    var lights: Int? = nil

    var body: some View {
        VStack(spacing: 14) {
            PausePicture(slot: slot, doorOpen: doorOpen, lights: lights)
            if prayed {
                // Prayed: the palm tick (done) where the time was.
                Image(systemName: "checkmark")
                    .font(.system(size: 52, weight: .heavy))
                    .foregroundStyle(Palette.palmDeep)
                    .frame(height: 84)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            } else if !done {
                ViewThatFits(in: .horizontal) {
                    ForEach([88, 64, 44] as [CGFloat], id: \.self) { size in
                        Text(time).font(Typo.display(size)).monospacedDigit().fixedSize()
                    }
                }
                .foregroundStyle(Palette.ink)
                // Baloo's line box stands taller than its numerals.
                .padding(.vertical, -14)
                .contentTransition(.numericText(countsDown: true))
                .animation(.default, value: time)
                .transition(.opacity)
            }
        }
    }
}
