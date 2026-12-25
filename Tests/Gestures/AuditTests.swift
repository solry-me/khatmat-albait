import XCTest

/// Apple's own accessibility check (Accessibility Inspector's audit) on every screen: words too faint for what is behind
/// them, controls without a name, too small to touch, cut off, or deaf to the text size. It reports and never fails: it
/// can't see a painting behind glass as an eye does, so each finding is for reading. Only when asked for by name:
/// `-f gestures=true -f only=AuditTests`; the findings are the `AUDIT` lines of `test.log`.
final class AuditTests: XCTestCase {
    func testHomeAndItsDays() throws {
        try audit(["home", "home-t2130", "home-behind", "home-lastten", "home-finished", "eid", "shawwal", "preramadan",
                   "pause", "pause-done", "completion-khatmah", "record", "year-plus"])
    }

    func testTheFamily() throws {
        try audit(["circle", "circle-t2130", "circle-empty", "circle-alone", "circle-finished", "circle-big", "circle-create",
                   "circle-join", "circle-settings", "circle-details", "circle-houses-plus", "juz", "juz-help"])
    }

    func testTheMushafAndSettings() throws {
        try audit(["reader", "reader-dark", "reader-pages", "reader-index", "reader-settings", "reader-family", "reader-done",
                   "lastten", "settings", "settings-data", "settings-widgets", "settings-times"])
    }

    func testSetupAndPlus() throws {
        try audit(["onboarding-welcome", "onboarding-you", "onboarding-who", "onboarding-name", "onboarding-location",
                   "onboarding-plan", "onboarding-try", "onboarding-notify", "paywall", "paywall-price", "paywall-price-t2130",
                   "paywall-cantafford", "onboarding-plus"])
    }

    private func audit(_ screens: [String]) throws {
        let kinds: [(XCUIAccessibilityAuditType, String)] = [
            (.contrast, "contrast"), (.elementDetection, "unseen"), (.hitRegion, "small"),
            (.sufficientElementDescription, "name"), (.dynamicType, "size"), (.textClipped, "clipped"), (.trait, "trait"),
        ]
        for screen in screens {
            let app = XCUIApplication()
            app.launchArguments = ["-screenshot", screen + "+ship"]
            app.launch()
            _ = app.buttons.firstMatch.waitForExistence(timeout: 60)
            sleep(3)
            // One kind at a time: a kind that gives up (a slow machine, a tree that moved) doesn't take the others with it.
            for (kind, name) in kinds {
                do {
                    try app.performAccessibilityAudit(for: kind) { issue in
                        let element = issue.element
                        let what = (element?.label ?? "").replacingOccurrences(of: "\n", with: " ").prefix(70)
                        let where_ = element.map { $0.frame }.map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" } ?? "-"
                        print("AUDIT \(screen) | \(name) | \(what) | \(where_) | \(issue.compactDescription)")
                        return true
                    }
                } catch {
                    print("AUDIT \(screen) | \(name) | - | - | not answered: \(error.localizedDescription)")
                }
            }
            print("AUDIT \(screen) | done")
        }
    }
}
