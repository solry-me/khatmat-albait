import Foundation

/// The files the app shares with its extensions: the day it leaves for the widgets and, in an app with the lock, the
/// lock's progress and the chosen apps.
enum AppGroup {
    #if TEST_COPY
    /// The copy on the owner's phone, signed by a free team: the real group's name is kept for the App Store.
    static let id = "group.app.khatmatalbait.test"
    #else
    static let id = "group.app.khatmatalbait"
    #endif
    static var defaults: UserDefaults? { UserDefaults(suiteName: id) }
}
