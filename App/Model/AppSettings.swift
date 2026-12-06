import Foundation
import WirdCore

/// Everything the user can change. Saved as JSON next to the reading state.
struct AppSettings: Codable, Equatable {
    enum ResetRule: String, Codable, CaseIterable { case afterFajr, midnight }
    enum ReaderTheme: String, Codable, CaseIterable { case auto, paper, night }

    var onboardingDone = false
    var displayName = ""
    /// Illustrated avatar in circles (AvatarKind raw value).
    var avatar: String?

    // Prayer
    var location: PrayerLocation?
    var method: PrayerMethod?          // nil = automatic from the country
    var hanafiAsr = false
    var hijriAdjustment = 0
    var prayerReminders = true
    var splitAfterPrayers = true       // «٤ صفحات بعد كل صلاة»

    // Wird
    /// A Ramadan khatmah chosen before Ramadan: it replaces the warm-up goal on 1 Ramadan.
    var scheduledGoal: WirdGoal?
    var resetRule: ResetRule = .afterFajr
    var readerFontSize: Double = 25
    var readerTheme: ReaderTheme = .auto

    // Last ten nights
    var nightReminderMinute = 2 * 60 + 30  // 2:30 am

    // Lock (Phase B; hidden behind FeatureFlags.lock)
    var lockEnabled = false
    var emergencyUnlocksUsed: [DayKey: Int] = [:]

    // Premium
    var cantAffordGranted = false

    var effectiveMethod: PrayerMethod {
        method ?? PrayerMethod.forCountry(location?.countryCode ?? Locale.current.region?.identifier)
    }

    var effectiveLocation: PrayerLocation { location ?? .makkah }
}

enum FeatureFlags {
    /// The Screen Time lock needs Apple's Family Controls entitlement (Phase B).
    /// Off until the entitlement is granted; see SPEC.md §2.
    static let lock = false
    /// Circles talk to Supabase once `Config.supabaseURL` is filled in; until then they run on-device.
    static var remoteCircles: Bool { !Config.supabaseURL.isEmpty }
}

enum Config {
    static let supabaseURL = "https://tkgtyrobvittcgdgfrce.supabase.co"
    static let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRrZ3R5cm9idml0dGNnZGdmcmNlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1NjYyMjcsImV4cCI6MjExMjE0MjIyN30.gWhfpjrMoy9a645WKmkN14FvZHLdllxquZYY3T8_y9I"   // public anon key (safe to ship; RLS protects data)
    static let privacyURL = URL(string: "https://solry-me.github.io/ba3d-wirdak/privacy.html")!
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let tanzilURL = URL(string: "https://tanzil.net")!
    static let inviteScheme = "baadwirdak"
}
