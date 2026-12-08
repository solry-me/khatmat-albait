import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The lock screen iOS shows over a chosen app until today's reading is done: the app's door icon,
/// how many pages are left, «فتح المصحف», and the short-unlock button while any are left today.
final class ShieldConfig: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { make() }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { make() }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { make() }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { make() }

    private func make() -> ShieldConfiguration {
        let progress = SharedProgress.load()
        let cream = UIColor(red: 1, green: 0.965, blue: 0.89, alpha: 1)
        let mustard = UIColor(red: 0.929, green: 0.667, blue: 0.2, alpha: 1)
        let teal = UIColor(red: 0.184, green: 0.369, blue: 0.345, alpha: 1)
        if let until = progress.prayerPauseUntil, until > Date() {
            // A prayer pause: say when the apps open, and offer nothing but closing.
            return ShieldConfiguration(
                backgroundBlurStyle: .systemThickMaterialDark,
                backgroundColor: teal,
                icon: UIImage(named: "ShieldIcon"),
                title: .init(text: LockText.pauseTitle, color: cream),
                subtitle: .init(text: LockText.pauseBody(until), color: cream.withAlphaComponent(0.8)),
                primaryButtonLabel: .init(text: LockText.pauseClose, color: UIColor(white: 0.08, alpha: 1)),
                primaryButtonBackgroundColor: mustard,
                secondaryButtonLabel: nil)
        }
        return ShieldConfiguration(
            backgroundBlurStyle: .systemThickMaterialDark,
            backgroundColor: teal,
            icon: UIImage(named: "ShieldIcon"),
            title: .init(text: LockText.shieldTitle(progress.pagesLeft), color: cream),
            subtitle: .init(text: LockText.shieldBody, color: cream.withAlphaComponent(0.8)),
            primaryButtonLabel: .init(text: LockText.openReader, color: UIColor(white: 0.08, alpha: 1)),
            primaryButtonBackgroundColor: mustard,
            secondaryButtonLabel: progress.emergencyLeft > 0 ? .init(text: LockText.emergency(progress.emergencyLeft), color: cream) : nil)
    }
}
