import SwiftUI
import WirdCore

struct NotifyStep: View {
    @Environment(AppModel.self) private var model
    var next: () -> Void

    var body: some View {
        StepScaffold(title: Copy.Onboarding.notifyTitle, subtitle: Copy.Onboarding.notifyBody,
                     primary: Copy.Onboarding.notifyAllow, secondary: Copy.Common.later,
                     onPrimary: {
                         Task {
                             await model.updateNotificationPermission(request: true)
                             model.settings.prayerReminders = true
                             model.settings.readingEnabled = true
                             next()
                         }
                     },
                     onSecondary: {
                         model.settings.prayerReminders = false
                         model.settings.readingEnabled = false
                         next()
                     },
                     footnote: Copy.Onboarding.notifyNoAds, fills: true) {
            LockScreenPreview()
        }
    }
}

/// What the reminders look like where they arrive: the phone's lock screen in the evening, with the
/// two that would be on it. Isha's, with the pages to read after it, and an hour later the evening's,
/// which only comes while pages are left. The times are this city's own. (They were two white cards on
/// the page; owner, 23 Dec 2026: "those look like normal card not really notification cards".)
private struct LockScreenPreview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.shortStep) private var short
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How many have arrived.
    @State private var arrived = ScreenshotMode.screen == nil ? 0 : 2

    var body: some View {
        let isha = model.prayerDayTimes?.time(.isha)
        let evening = isha.map { $0.addingTimeInterval(60 * 60) }       // as ReminderPlanner has it
        // With no pages due at Isha the preview is the plain prayer line, never «بعدها ٠ صفحة».
        let pages = model.prayerSplit.last ?? 0
        // Down from no further than the gap under the clock: on a small phone a reminder came half transparent over it.
        let gap: CGFloat = short ? 6 : 22, arrives = AnyTransition.offset(y: -gap).combined(with: .opacity)
        VStack(spacing: 0) {
            VStack(spacing: -6) {
                Text(ArabicDate.weekdayAndHijri(model.hijriToday, gregorian: model.civilToday.startDate(in: model.timeZone), tz: model.timeZone))
                    .font(Typo.ui(16, .medium))
                Text(verbatim: evening.map { Self.dial($0, model.timeZone) } ?? "٩:٣٠")
                    .font(Typo.display(short ? 44 : 76)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .padding(.vertical, -8)
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .combine)
            Spacer(minLength: gap)
            VStack(spacing: 8) {
                if arrived > 1 {
                    banner(title: Copy.Notify.wirdTitle, body: Copy.Notify.wirdBody, time: Copy.Onboarding.notifyPreviewNow)
                        .transition(arrives)
                }
                if arrived > 0 {
                    banner(title: Copy.Prayer.name(.isha),
                           body: pages > 0 ? Copy.Notify.prayerWithPages(.isha, pages: pages) : Copy.Notify.prayer(.isha),
                           time: arrived > 1 ? (isha?.clock(model.timeZone).arabicDigits ?? "") : Copy.Onboarding.notifyPreviewNow)
                        .transition(arrives)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, short ? 10 : 30)
        .padding(.bottom, 12)
        // The largest text needs more than a screen's height for its two reminders, and was cut at 500: it grows, and
        // the step scrolls.
        .frame(maxWidth: .infinity, minHeight: short ? 250 : 320, maxHeight: typeSize.isAccessibilitySize ? nil : 500)
        .background {
            GeometryReader { g in
                SkyPainting(moment: .still(.isha), size: g.size)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 40, style: .continuous))
        .modifier(CardShadow())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Onboarding.notifyPreview)
        .task {
            guard arrived == 0 else { return }
            // At the largest text each one makes the page longer.
            if reduceMotion || typeSize.isAccessibilitySize { arrived = 2; return }
            for wait in [0.5, 1.3] {
                try? await Task.sleep(for: .seconds(wait))
                if Task.isCancelled { return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { arrived += 1 }
            }
        }
    }

    /// The lock screen's own way with the time: digits alone, no «م».
    private static func dial(_ date: Date, _ zone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute], from: date)
        let hour = ((c.hour ?? 0) + 11) % 12 + 1
        return String(format: "%d:%02d", hour, c.minute ?? 0).arabicDigits
    }

    /// iOS's own banner: the app's icon, its title and time on one line, the message under them, on
    /// light glass whatever the page's theme.
    private func banner(title: String, body: String, time: String) -> some View {
        HStack(spacing: 10) {
            AppIconTile(size: 38)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title).font(Typo.ui(15, .bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Text(time).font(Typo.small).opacity(0.72)
                        .takesTurns(time, at: .trailing)        // «الآن» until the next one comes
                }
                Text(body).font(Typo.ui(13.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(Palette.onAccent)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
