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
                Text(title).font(Typo.display(28)).foregroundStyle(Palette.ink)
                Text(subtitle).font(Typo.ui(14, .medium)).foregroundStyle(Palette.ink2)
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
            VStack(alignment: .leading, spacing: 0) {
                PauseHeader(title: done ? Copy.Home.accepted : Copy.Pause.activeTitle,
                            subtitle: done ? Copy.Pause.logged(pause.slot) : Copy.Pause.subtitle(pause.slot),
                            color: Palette.lilac, close: close)
                // One group, centred in the space under the header: no empty gap between a top
                // section and a bottom one.
                VStack(spacing: 20) {
                    timer(left: left, total: total, done: done)
                    if !done { steps(elapsed: total - left) }
                    if pause.locks { status(done: done) }
                    Group {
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
                    .padding(.top, 6)
                }
                .frame(maxHeight: .infinity)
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
        PauseClock(slot: pause.slot, fraction: left / total, time: clock(left), done: done)
            .frame(width: 300, height: 300)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(done ? Copy.Pause.logged(pause.slot) : "\(Copy.Pause.untilEnd) \(clock(left))")
    }

    /// The three steps as outlined pills, after Sukoon's: a coloured number dot and the word. They
    /// are labels (outline, no raised edge). Done steps show a tick; the one for now is tinted.
    private func steps(elapsed: TimeInterval) -> some View {
        let current = elapsed < 60 ? 0 : (elapsed < 5 * 60 ? 1 : 2)
        let dots = [Palette.sky, Palette.palm, Palette.saffron]
        return HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                HStack(spacing: 7) {
                    ZStack {
                        Circle().fill(dots[i])
                        Circle().strokeBorder(Palette.edge, lineWidth: 1.5)
                        if i < current {
                            Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Palette.onAccent)
                        } else {
                            Text((i + 1).ar).font(Typo.ui(13, .bold)).foregroundStyle(Palette.onAccent)
                        }
                    }
                    .frame(width: 26, height: 26)
                    Text(Copy.Pause.steps[i])
                        .font(Typo.ui(15, .bold))
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Capsule().fill(i == current ? Palette.saffronSoft : Palette.card))
                .overlay(Capsule().strokeBorder(Palette.edge, lineWidth: 2))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Status: a filled, outlined pill with a lock (after Sukoon's). A label, so no raised edge.
    private func status(done: Bool) -> some View {
        Label(done ? Copy.Pause.appsOpen : Copy.Pause.locked(model.lock.chosenCount),
              systemImage: done ? "lock.open.fill" : "lock.fill")
            .font(Typo.ui(15, .bold))
            .foregroundStyle(Palette.onAccent)
            .padding(.horizontal, 22)
            .frame(height: 46)
            .background(Capsule().fill(done ? Color(hex: 0xCFE3CF) : Color(hex: 0x8FA77F)))
            .overlay(Capsule().strokeBorder(Palette.edge, lineWidth: 2))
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

/// The countdown as a window onto the prayer's own painting. A veil in the prayer's deep sky colour
/// covers it and drops as time runs out, its edge marked in saffron, like sand in an hourglass; when
/// the pause ends the whole painting is lit. The time sits on its own small dark label stuck to the
/// painting, so it reads over any sky. Square, raised card, as in Sukoon's; the rest is ours.
private struct PauseClock: View {
    let slot: PrayerSlot?
    /// Time left, 0–1.
    let fraction: Double
    let time: String
    let done: Bool

    /// Deep versions of the minis' skies (the veil and the label).
    private var deep: Color {
        switch slot {
        case .fajr: return Color(hex: 0x2B2A5C)
        case .asr: return Color(hex: 0x6E3A16)
        case .maghrib: return Color(hex: 0x3E2045)
        case .isha: return Color(hex: 0x141A36)
        default: return Color(hex: 0x24496A)        // Dhuhr, and the morning
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        let cream = Color(hex: 0xFFF6E3)
        let f = done ? 0 : max(0, min(1, fraction))
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                Image(Art.skyCard((slot ?? .dhuhr).rawValue))
                    .resizable()
                    .scaledToFill()
                    .frame(width: g.size.width, height: g.size.height)
                // The veil: what's left of the pause.
                Rectangle()
                    .fill(deep.opacity(0.78))
                    .frame(height: g.size.height * f)
                    .overlay(alignment: .top) {
                        if f > 0.01 && f < 0.99 { Rectangle().fill(Palette.saffron).frame(height: 3) }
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
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 46, weight: .heavy))
                        .foregroundStyle(Palette.saffron)
                        .frame(width: 104, height: 104)
                } else {
                    VStack(spacing: 0) {
                        Text(time)
                            .font(Typo.display(50))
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
            .background(plate.fill(deep.opacity(0.92)))
            .overlay(plate.strokeBorder(Palette.edge, lineWidth: 2))
            .background(plate.fill(Palette.edge).offset(x: 2, y: 3))
        }
        .overlay(shape.strokeBorder(Palette.edge, lineWidth: 2))
        .background(shape.fill(Palette.edge).offset(x: 3, y: 5))
        .environment(\.layoutDirection, .leftToRight)
    }
}
