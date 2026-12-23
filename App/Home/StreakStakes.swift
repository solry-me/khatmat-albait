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

    /// Home's one uninvited word about Plus: after a finished day, at most once a week, and not for a month
    /// after «ليس الآن». Never over reading, prayer, the family or a run in trouble.
    var plusCardDue: Bool {
        if ScreenshotMode.screen == "home-plus" { return true }
        guard !isPremium, isWirdDone, celebration == nil else { return false }
        if let hidden = settings.plusCardHidden, today.days(since: hidden) < 30 { return false }
        guard let shown = settings.plusCardShown else { return true }
        return shown == today || today.days(since: shown) >= 7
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
        let moves = on && !reduceMotion && ScreenshotMode.screen == nil
        content
            .opacity(on ? (moves ? (low ? 0.25 : 0.95) : 0.45) : 1)
            .animation(moves ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true) : .default, value: low)
            .task(id: moves) { low = moves }
    }
}

/// Runs once most of the view is on screen, not when a page merely lays it out further down. (Before iOS 18
/// there is no telling the two apart.)
struct WhenSeen: ViewModifier {
    let action: () -> Void

    init(_ action: @escaping () -> Void) { self.action = action }

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollVisibilityChange(threshold: 0.5) { seen in if seen { action() } }
        } else {
            content.onAppear(perform: action)
        }
    }
}
