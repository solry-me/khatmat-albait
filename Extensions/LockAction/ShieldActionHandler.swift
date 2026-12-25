import ManagedSettings
import UserNotifications

/// What the lock screen's buttons do.
/// - «فتح المصحف»: iOS doesn't let a shield open another app, so a notification is sent that
///   opens the reader at the bookmark when tapped (AppDelegate handles `open: reader`).
/// - The short-unlock button: the shields come down for five minutes (the monitor puts them back).
/// - «إغلاق», at a prayer or in a pause: the app closes.
final class ShieldActionHandler: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    private func respond(_ action: ShieldAction, _ done: @escaping (ShieldActionResponse) -> Void) {
        let progress = SharedProgress.load()
        // Nothing holds the apps any more, but iOS hasn't called the monitor, or its call is still to come: open them now.
        guard progress.shouldShield else { LockShield.settle(); done(.defer); return }
        // During a prayer pause the shield has one button, and it just closes the app.
        if progress.inPrayerPause { done(.close); return }
        switch action {
        case .primaryButtonPressed where progress.prayer(at: Date()) != nil:
            done(.close)
        case .primaryButtonPressed:
            let content = UNMutableNotificationContent()
            content.title = LockText.appName
            content.body = LockText.openReaderNote
            content.sound = .default
            content.userInfo = ["open": "reader"]
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "open-reader", content: content, trigger: nil))
            done(.close)
        case .secondaryButtonPressed:
            // `.defer` lets iOS re-check the (now lifted) shield instead of closing the app.
            done(LockShield.startEmergency() ? .defer : .none)
        default:
            // iOS 27 adds submenu items to the shield; we show none, so anything else just closes.
            // (`default`, not `@unknown default`: the new cases don't exist in the iOS 26 SDK.)
            done(.close)
        }
    }
}
