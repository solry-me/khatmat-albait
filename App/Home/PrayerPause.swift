import SwiftUI
import WirdCore

/// «وقفة للصلاة», after Sukoon's pray flow: choose how long, the chosen apps lock for that long,
/// then a calm timer with three quiet steps. At the end the prayer
/// is ticked, the apps open, and the pages that follow the prayer are one tap away.
///
/// Pressable things are raised (an ink edge underneath). Labels, steps and status are flat, and
/// notes are dashed, so nothing here only looks like a button.
struct PrayerPauseFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var openReader: () -> Void
    @State private var minutes = 20
    /// The pause as it started, kept after the model ends it so its end can still be shown.
    @State private var shown: PrayerPause?

    var body: some View {
        Group {
            if let pause = shown ?? model.settings.activePause {
                PauseRunning(pause: pause, openReader: { dismiss(); openReader() }, close: { dismiss() })
            } else {
                setup
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.paper.ignoresSafeArea())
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
                    IconTile(symbol: "hourglass", color: Palette.sky)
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
                Label(Copy.Pause.begin, systemImage: locks ? "lock.fill" : "hands.and.sparkles.fill")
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

/// Back button, title and subtitle, with the pray icon. The icon is decoration (flat).
private struct PauseHeader: View {
    let title: String
    let subtitle: String
    var color: Color = Palette.saffron
    var close: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            BackTile(color: color, label: Copy.Reader.backHome, action: close)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typo.display(26)).foregroundStyle(Palette.ink)
                Text(subtitle).font(Typo.caption).foregroundStyle(Palette.ink2)
            }
            Spacer(minLength: 8)
            Image(systemName: "hands.and.sparkles.fill")
                .font(.system(size: 26))
                .foregroundStyle(Palette.ink)
                .accessibilityHidden(true)
        }
        .padding(.top, 12)
    }
}

/// The pause running: a ring over the prayer's painting counting down, the three steps, the lock
/// status, and "I've prayed". When the time is up (or after "I've prayed"): «تقبّل الله», the
/// prayer is ticked, and the pages that follow it.
private struct PauseRunning: View {
    @Environment(AppModel.self) private var model
    let pause: PrayerPause
    var openReader: () -> Void
    var close: () -> Void
    @State private var ended = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            // Screenshots freeze the clock at the demo's "now".
            let now = ScreenshotMode.screen == nil ? context.date : model.now
            let total = max(1, pause.end.timeIntervalSince(pause.start))
            let left = max(0, pause.end.timeIntervalSince(now))
            let done = ended || left <= 0
            VStack(alignment: .leading, spacing: 18) {
                PauseHeader(title: done ? Copy.Home.accepted : Copy.Pause.activeTitle,
                            subtitle: done ? Copy.Pause.logged(pause.slot) : Copy.Pause.subtitle(pause.slot),
                            color: Palette.lilac, close: close)
                timer(left: left, total: total, done: done)
                if !done { steps(elapsed: total - left) }
                if pause.locks { status(done: done) }
                Spacer(minLength: 8)
                if done {
                    doneActions
                } else {
                    Button {
                        withAnimation(.spring(response: 0.45)) { ended = true }
                        model.finishPause()
                    } label: {
                        Label(Copy.Pause.finish, systemImage: "checkmark")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(.bottom, 12)
            .onChange(of: done) { _, isDone in
                if isDone { model.finishPause() }
            }
        }
        .sensoryFeedback(.success, trigger: ended)
    }

    /// The countdown dial (display only).
    private func timer(left: TimeInterval, total: TimeInterval, done: Bool) -> some View {
        PauseClock(fraction: left / total, time: clock(left), done: done)
            .frame(width: 320, height: 320)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(done ? Copy.Pause.logged(pause.slot) : "\(Copy.Pause.untilEnd) \(clock(left))")
    }

    /// A guide, not buttons: flat numbered steps. The one for now is filled; past ones are ticked.
    private func steps(elapsed: TimeInterval) -> some View {
        let current = elapsed < 60 ? 0 : (elapsed < 5 * 60 ? 1 : 2)
        return HStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { i in
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(i < current ? Palette.palmSoft : (i == current ? Palette.saffron : Color.clear))
                        Circle().strokeBorder(i == current ? Palette.edge : Palette.ink3, lineWidth: 1.5)
                        if i < current {
                            Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Palette.ink)
                        } else {
                            Text((i + 1).ar).font(Typo.smallBold).foregroundStyle(i == current ? Palette.onAccent : Palette.ink3)
                        }
                    }
                    .frame(width: 28, height: 28)
                    Text(Copy.Pause.steps[i])
                        .font(i == current ? Typo.bodyBold : Typo.body)
                        .foregroundStyle(i == current ? Palette.ink : Palette.ink2)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Status, flat and tinted.
    private func status(done: Bool) -> some View {
        Label(done ? Copy.Pause.appsOpen : Copy.Pause.locked(model.lock.chosenCount),
              systemImage: done ? "lock.open.fill" : "lock.fill")
            .font(Typo.captionBold)
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(Capsule().fill(done ? Palette.palmSoft : Palette.saffronSoft))
            .frame(maxWidth: .infinity)
    }

    /// Two buttons and nothing floating: the next step says what it is («قراءة ٤ صفحات»), and the
    /// way back is a flat button of the same width.
    @ViewBuilder private var doneActions: some View {
        let pages = model.pagesAfter(pause.slot)
        if pages > 0 {
            VStack(spacing: 12) {
                Button(action: openReader) {
                    Label(Copy.Pause.readPages(pages), systemImage: "book.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                Button(Copy.Reader.backHome, action: close)
                    .buttonStyle(SecondaryButtonStyle())
            }
        } else {
            Button(Copy.Reader.backHome, action: close)
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60).arabicDigits
    }
}

/// The countdown, after Sukoon's: a square dark teal card a little narrower than the screen,
/// raised, with a strip of tape on its corner; a thick saffron ring with a thin ink line just
/// inside it, emptying from the top as the pause runs; the pray icon in saffron and the time in
/// cream. Too big to read as a button, so it keeps the raised edge.
private struct PauseClock: View {
    /// Time left, 0–1.
    let fraction: Double
    let time: String
    let done: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        let cream = Color(hex: 0xFFF6E3)
        let f = done ? 1 : max(0, min(1, fraction))
        ZStack {
            // The ring: saffron band (what's left) on a faint track, then a thin ink line inside.
            Circle().stroke(cream.opacity(0.12), lineWidth: 13)
                .padding(26)
            Circle().trim(from: 0, to: f)
                .stroke(Palette.saffron, style: StrokeStyle(lineWidth: 13, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(26)
            Circle().stroke(Palette.edge, lineWidth: 2.5)
                .padding(26 + 6.5 + 5)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 70, weight: .heavy))
                    .foregroundStyle(Palette.saffron)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "hands.and.sparkles.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Palette.saffron)
                    Text(time)
                        .font(Typo.display(60))
                        .monospacedDigit()
                        .foregroundStyle(cream)
                    Text(Copy.Pause.untilEnd)
                        .font(Typo.ui(14, .semibold))
                        .foregroundStyle(cream.opacity(0.75))
                }
            }
        }
        .background(shape.fill(Palette.teal))
        .overlay(shape.strokeBorder(Palette.edge, lineWidth: 2))
        .background(shape.fill(Palette.edge).offset(x: 3, y: 5))
        .overlay(alignment: .topLeading) {
            // A strip of tape on the corner.
            RoundedRectangle(cornerRadius: 2)
                .fill(Palette.saffron.opacity(0.75))
                .frame(width: 64, height: 22)
                .rotationEffect(.degrees(-8))
                .offset(x: 34, y: -8)
        }
        // Drawing coordinates: an Arabic layout must not mirror the ring's start.
        .environment(\.layoutDirection, .leftToRight)
    }
}
