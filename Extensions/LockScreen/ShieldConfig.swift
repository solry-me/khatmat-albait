import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The lock screen iOS shows over a chosen app: the app's door icon, what holds it and what opens it, and what can be done.
/// - Until today's reading is done: how many pages are left, «فتح المصحف», and the short unlock while any are left today.
/// - At a prayer's time: which prayer, until when, «إغلاق», and the short unlock.
/// - In a pause begun by hand: until when, and nothing but «إغلاق».
final class ShieldConfig: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { make() }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { make() }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { make() }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { make() }

    private func make() -> ShieldConfiguration {
        let progress = SharedProgress.load(), now = Date()
        let short = progress.emergencyLeft > 0 ? LockText.emergency(progress.emergencyLeft) : nil
        if progress.inPrayerPause(at: now), let until = progress.prayerPauseUntil {
            return screen(LockText.pauseTitle, LockText.pauseBody(until, thenReading: progress.readingHolds(at: until)), button: LockText.pauseClose)
        }
        // iOS hasn't called the monitor yet: the button opens the apps (ShieldActionHandler).
        guard progress.shouldShield(at: now) else { return screen(LockText.overTitle, nil, button: LockText.overButton) }
        if let prayer = progress.prayer(at: now) {
            return screen(LockText.prayerTitle(prayer.slot), LockText.prayerBody(prayer.end), button: LockText.pauseClose, second: short)
        }
        return screen(LockText.shieldTitle(progress.pagesLeft), LockText.shieldBody, button: LockText.openReader, second: short)
    }

    private func screen(_ title: String, _ body: String?, button: String, second: String? = nil) -> ShieldConfiguration {
        let cream = UIColor(red: 1, green: 0.965, blue: 0.89, alpha: 1)
        return ShieldConfiguration(
            backgroundBlurStyle: .systemThickMaterialDark,
            backgroundColor: UIColor(red: 0.184, green: 0.369, blue: 0.345, alpha: 1),        // teal
            icon: UIImage(named: "ShieldIcon"),
            title: .init(text: title, color: cream),
            subtitle: body.map { .init(text: $0, color: cream.withAlphaComponent(0.8)) },
            primaryButtonLabel: .init(text: button, color: UIColor(white: 0.08, alpha: 1)),
            primaryButtonBackgroundColor: UIColor(red: 0.929, green: 0.667, blue: 0.2, alpha: 1),        // mustard
            secondaryButtonLabel: second.map { .init(text: $0, color: cream) })
    }
}
