import SwiftUI
import WirdCore

/// What there is to lose, said by the light and never as blame: a run about to end tonight, and one that
/// went out. (Owner, 23 Dec 2026: "make the user feel like the los something if they didnt log their day".)
/// Nothing here speaks of the prayer or of what is owed; only of days that were lit.
extension AppModel {
    /// The run that ends tonight unless today's reading is done: from Maghrib, for two days or more.
    var runAtRisk: Int? {
        if ScreenshotMode.screen == "home-risk" { return streak }
        guard streak >= 2, !isWirdDone, targetToday > 0, !isPausedToday, prayerDay == today,
              let maghrib = prayerDayTimes?.time(.maghrib), maghrib <= now else { return nil }
        return streak
    }

    /// The run that went out in the last few days, until reading lights a new one.
    var runLost: Int? {
        if ScreenshotMode.screen == "home-lost" { return 11 }
        guard !isWirdDone, targetToday > 0, !isPausedToday else { return nil }
        return Insights.lostRun(of: state, today: today)
    }
}

/// «انطفأت مواظبة ١١ يومًا»: the star that was lit, out, and the way to light it again.
struct LostRunCard: View {
    let days: Int
    let read: () -> Void

    var body: some View {
        Button(action: read) {
            HStack(spacing: 14) {
                StarShape().stroke(Palette.ink3, style: StrokeStyle(lineWidth: 2.5, dash: [5, 5]))
                    .frame(width: 42, height: 42)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.Home.runLost(days)).font(Typo.display(18)).foregroundStyle(Palette.ink)
                    Text(Copy.Home.runLostLine).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Chevron()
            }
            .panel(padding: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
    }
}

/// A lamp running low: its light sinks and comes back, slowly.
struct Fading: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var low = false

    func body(content: Content) -> some View {
        let moves = on && !reduceMotion && !ScreenshotMode.still
        content
            .opacity(on ? (moves ? (low ? 0.25 : 0.95) : 0.45) : 1)
            .animation(moves ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true) : .default, value: low)
            .task(id: moves) { low = moves }
    }
}

/// The streak in the Home header: the Najdi star and the days, on clear glass like the settings beside it. Opens the
/// record. The star never stands alone: before the first day it is unlit, and beside it is what it opens.
struct StreakTile: View {
    let days: Int
    /// Tonight would end it: the star sinks and comes back like a lamp running low.
    var fading = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if days == 0 {
                    StarShape().stroke(Palette.ink3, lineWidth: 2).frame(width: 19, height: 19)
                } else {
                    NajdiStar().modifier(Fading(on: fading))
                }
                // «٠» alone is a dot: with no days yet it is named for what it opens.
                Text(days == 0 ? Copy.Record.title : Copy.Common.days(days))
                    .font(Typo.display(17))
                    .foregroundStyle(Palette.ink)
                    // The header's glass is a fixed 46 pt: large text shrinks inside it.
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 3)       // Baloo sits high in its line box
            }
            .padding(.horizontal, 14)
            .foregroundStyle(Palette.ink)
            .frame(minWidth: 46)
            .frame(height: 46)
            .contentShape(Capsule())
            .glassSurface(in: Capsule())
        }
        .buttonStyle(GlassPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.Home.streak(days))
        .accessibilityHint(Copy.Record.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

/// The streak's mark, everywhere it appears: the Najdi star, cream with an ink line.
struct NajdiStar: View {
    var body: some View {
        StarShape().fill(Palette.onNight).overlay(StarShape().stroke(Palette.onAccent, lineWidth: 2))
            .frame(width: 19, height: 19)
            .accessibilityHidden(true)
    }
}
