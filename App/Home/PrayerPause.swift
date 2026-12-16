import SwiftUI
import WirdCore

/// «وقفة للصلاة», after Sukoon's pray flow: choose how long, the chosen apps lock for that long,
/// then a calm timer with three quiet steps. Only "I've prayed" records the prayer.
/// One flat button at the bottom: «أنهيتُ صلاتي» while it runs, then the way back.
///
/// Pressable things are raised (an ink edge underneath). Labels, steps and status are flat, and
/// notes are dashed, so nothing here only looks like a button.
struct PrayerPauseFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 20
    /// The pause as it started, kept after the model ends it so its end can still be shown.
    @State private var shown: PrayerPause?

    var body: some View {
        Group {
            if let pause = shown ?? model.settings.activePause {
                PauseRunning(pause: pause, close: { dismiss() })
            } else {
                setup
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(SkyBackdrop())
        .onAppear {
            minutes = model.settings.pauseMinutes
            shown = model.settings.activePause
        }
    }

    private var setup: some View {
        let lock = model.lock
        let locks = FeatureFlags.lock && lock.canPausePrayer
        return VStack(alignment: .leading, spacing: 18) {
            PauseHeader(title: Copy.Pause.title, subtitle: Copy.Pause.subtitle(model.currentPrayer), close: { dismiss() })

            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    IconTile(symbol: "hourglass")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Copy.Pause.howLong).font(Typo.title).foregroundStyle(Palette.ink)
                        Text(locks ? Copy.Pause.howLongLocks : Copy.Pause.howLongCalm)
                            .font(Typo.caption).foregroundStyle(Palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    // The chosen length is a label, so it's flat.
                    VStack(spacing: 0) {
                        Text(minutes.ar).font(Typo.display(30)).foregroundStyle(Palette.onAccent)
                        Text(Copy.Pause.minuteUnit).font(Typo.smallBold).foregroundStyle(Palette.onAccent.opacity(0.75))
                    }
                    .frame(width: 80, height: 80)
                    .background(Circle().fill(Palette.saffron))
                    .accessibilityElement(children: .combine)
                }
                // Choices: flat outlined capsules; the chosen one is filled.
                HStack(spacing: 8) {
                    ForEach([15, 20, 30, 45], id: \.self) { m in
                        Button { withAnimation(.spring(response: 0.3)) { minutes = m } } label: {
                            Text(Copy.Pause.minutes(m)).font(Typo.ui(14, .bold))
                        }
                        .buttonStyle(ChoiceChipStyle(on: m == minutes))
                    }
                }
            }
            .sticker(padding: 18, radius: Metrics.heroRadius, lift: 4)

            // A note, not a control: dashed and flat.
            HStack(spacing: 10) {
                Image(systemName: locks ? "lock.fill" : "lock.open")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(locks ? Palette.palm : Palette.ink3)
                Text(locks ? Copy.Pause.locksNote(lock.chosenCount) : Copy.Pause.noLockNote)
                    .font(Typo.caption).foregroundStyle(Palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .dashed(padding: 14)

            Button {
                model.startPause(minutes: minutes)
                withAnimation(.spring(response: 0.45)) { shown = model.settings.activePause }
            } label: {
                Text(Copy.Pause.begin)       // the lock, if any, is said in the note above
            }
            .buttonStyle(PrimaryButtonStyle())

            if locks {
                Text(Copy.Pause.shortest)
                    .font(Typo.small).foregroundStyle(Palette.ink3)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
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

/// The pause running: the prayer's sky under a veil that drops with the time, the three steps and
/// the lock status, centred; "I've prayed" at the bottom, still there after the time is up. Once
/// it's pressed, the way back takes its place. Only confirmation ticks the prayer.
private struct PauseRunning: View {
    @Environment(AppModel.self) private var model
    let pause: PrayerPause
    var close: () -> Void
    @State private var prayed = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            // Screenshots freeze the clock at the demo's "now".
            let now = ScreenshotMode.screen == nil ? context.date : model.now
            let total = max(1, pause.end.timeIntervalSince(pause.start))
            let left = max(0, pause.end.timeIntervalSince(now))
            let done = prayed || left <= 0
            VStack(alignment: .leading, spacing: 0) {
                PauseHeader(title: prayed ? Copy.Home.accepted : done ? Copy.Pause.ended : Copy.Pause.activeTitle,
                            subtitle: prayed ? Copy.Pause.logged(pause.slot) : Copy.Pause.subtitle(pause.slot),
                            close: close)
                // The clock, steps and status as one group, centred between the header and the button.
                // Timeout leaves the prayer step unticked.
                VStack(spacing: 20) {
                    timer(left: left, total: total, done: done)
                    steps(elapsed: prayed ? .infinity : total - left)
                    if pause.locks { status(done: done) }
                }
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
                        Label(Copy.Pause.finish, systemImage: "checkmark")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(.bottom, 12)
            .onChange(of: left <= 0) { _, expired in
                if expired { model.finishPause(prayed: false) }
            }
        }
        .sensoryFeedback(.success, trigger: prayed)
    }

    /// The countdown (display only): a square as wide as the page allows, smaller on short phones.
    private func timer(left: TimeInterval, total: TimeInterval, done: Bool) -> some View {
        PauseClock(slot: pause.slot, fraction: left / total, time: clock(left), done: done, prayed: prayed,
                   doorOpen: model.isWirdDone, lights: model.litVents)
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(done ? (prayed ? Copy.Pause.logged(pause.slot) : Copy.Pause.ended) : "\(Copy.Pause.untilEnd) \(clock(left))")
    }

    /// The three steps as outlined pills, after Sukoon's: a coloured number dot and the word. They
    /// are labels (outline, no raised edge). The one for now is tinted; ones the clock has passed
    /// fade. A timer can't know anyone made wudu, so nothing is ticked until «أنهيت صلاتي»
    /// (elapsed = infinity) ticks all three.
    private func steps(elapsed: TimeInterval) -> some View {
        let current = elapsed.isInfinite ? 3 : (elapsed < 60 ? 0 : (elapsed < 5 * 60 ? 1 : 2))
        return HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                HStack(spacing: 7) {
                    if elapsed.isInfinite {
                        CheckDot(kind: .done, size: 26)
                    } else {
                        // Neutral numbers at full contrast; only the stage of now is saffron. (Sky
                        // and palm dots read as "close" and "done".)
                        let now = i == current
                        ZStack {
                            Circle().fill(now ? Palette.saffron : Palette.well)
                            Text((i + 1).ar).font(Typo.ui(13, .bold)).foregroundStyle(now ? Palette.onAccent : Palette.ink)
                        }
                        .frame(width: 26, height: 26)
                    }
                    Text(Copy.Pause.steps[i])
                        .font(Typo.ui(15, .bold))
                        .foregroundStyle(i < current && !elapsed.isInfinite ? Palette.ink2 : Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background {
                    if i == current { Capsule().fill(Palette.saffronSoft.opacity(0.85)) } else { Capsule().fill(.ultraThinMaterial) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Status, with a lock: the one badge (a label, so flat). Palm once the apps are open again.
    private func status(done: Bool) -> some View {
        let open = !model.lock.shieldsUp
        // After the pause the day's lock may still hold them: say why.
        return Badge(text: open ? Copy.Pause.appsOpen
                     : (done ? Copy.Pause.lockedUntilReading : Copy.Pause.locked(model.lock.chosenCount)),
              tone: open ? .done : .plain, icon: open ? "lock.open.fill" : "lock.fill")
            .frame(maxWidth: .infinity)
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60).arabicDigits
    }
}

/// The countdown as a window onto the prayer's sky: Home's own house painting at the moment the
/// prayer's time began (SkyMoment.still), the same frame, sun and moon, so the card and Home match
/// exactly then. A veil in the prayer's deep sky colour covers it and drops as time runs out, like
/// sand in an hourglass; when the pause ends the whole painting is lit. The time sits on its own
/// small dark label stuck to the painting, so it reads over any sky.
private struct PauseClock: View {
    let slot: PrayerSlot?
    /// Time left, 0–1.
    let fraction: Double
    let time: String
    let done: Bool
    let prayed: Bool
    /// Today's reading is done, so the house's door is open, as on Home.
    var doorOpen = false
    /// The vents lit so far today, as on Home (at Isha, the same house as Home's).
    var lights: Int? = nil

    private var frame: SkyFrame { slot.flatMap { SkyFrame(rawValue: $0.rawValue) } ?? .dhuhr }

    /// Deep versions of the prayers' skies (the veil and the label).
    private var deep: Color {
        switch slot {
        case .fajr: return Color(hex: 0x2B2A5C)
        case .asr: return Color(hex: 0x6E3A16)
        case .maghrib: return Color(hex: 0x3E2045)
        case .isha: return Color(hex: 0x141A22)          // the night page (DARK.md), not indigo
        default: return Color(hex: 0x24496A)        // Dhuhr, and the morning
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        let cream = Color(hex: 0xFFF6E3)
        let f = done ? 0 : max(0, min(1, fraction))
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                SkyPainting(moment: .still(frame), size: g.size, doorOpen: doorOpen, lights: lights)
                // The veil: what's left of the pause. Its top edge is soft, like dusk falling, so
                // it never reads as a hard overlay line across the sky.
                VStack(spacing: 0) {
                    LinearGradient(colors: [deep.opacity(0), deep.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                        .frame(height: f > 0 ? 36 : 0)
                    Rectangle()
                        .fill(deep.opacity(0.45))
                        .frame(height: g.size.height * f)
                }
                .animation(.linear(duration: 1), value: f)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .clipShape(shape)
        .overlay {
            // The label with the time, stuck to the painting.
            let plate = RoundedRectangle(cornerRadius: 22, style: .continuous)
            Group {
                if prayed {
                    // Prayed: the palm tick (done), in night palm since the plate is always deep
                    // (day palm is 2.8:1 on Asr's brown).
                    Image(systemName: "checkmark")
                        .font(.system(size: 54, weight: .heavy))
                        .foregroundStyle(Color(hex: 0x8FB89A))
                        .frame(width: 120, height: 120)
                } else if done {
                    // Timed out: the words, not a zero clock (Arabic zeros read as a cluster of
                    // dots, and an hourglass looked like more waiting).
                    Text(Copy.Pause.timeUp)
                        .font(Typo.display(26))
                        .foregroundStyle(cream)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 18)
                } else {
                    VStack(spacing: 0) {
                        Text(time)
                            .font(Typo.display(58))
                            .monospacedDigit()
                            .foregroundStyle(cream)
                        Text(Copy.Pause.untilEnd)
                            .font(Typo.ui(13, .medium))
                            .foregroundStyle(cream.opacity(0.8))
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                }
            }
            // A frosted plate over the painting (a standard material: the countdown is content,
            // so it isn't glass), dark so the cream numbers read in every light.
            .background(plate.fill(deep.opacity(0.35)))
            .background(.ultraThinMaterial, in: plate)
            .environment(\.colorScheme, .dark)
        }
        .modifier(CardShadow())
        .environment(\.layoutDirection, .leftToRight)
    }
}
