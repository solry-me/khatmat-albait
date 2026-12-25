import Foundation
import WirdCore

extension AppSettings {
    var hijri: HijriCalendar {
        HijriCalendar(adjustment: hijriAdjustment, timeZone: effectiveLocation.timeZone,
                      ramadanLength: ramadanLength ?? [:])
    }

    /// Choosing the computed length again removes just this year's override.
    mutating func setRamadanLength(_ length: Int, for year: Int) {
        let computed = HijriCalendar(timeZone: effectiveLocation.timeZone).monthLength(year: year, month: HijriDate.ramadan)
        var lengths = ramadanLength ?? [:]
        lengths[year] = length == computed ? nil : length
        ramadanLength = lengths.isEmpty ? nil : lengths
    }

    var reminderOptions: ReminderOptions {
        ReminderOptions(location: effectiveLocation, method: effectiveMethod,
                        hanafiAsr: hanafiAsr, prayerReminders: prayerReminders,
                        splitAfterPrayers: splitAfterPrayers, readingSlots: readingSlots,
                        scheduledGoal: scheduledGoal, resetsAtFajr: resetRule == .afterFajr,
                        readingReminders: readingEnabled, nightReminderMinute: nightEnabled ? nightReminderMinute : nil,
                        shares: shares, openedOn: openedOn)
    }

    var effectiveMethod: PrayerMethod {
        method ?? effectiveLocation.automaticMethod
    }

    var effectiveLocation: PrayerLocation { location ?? .makkah }
}

/// `lock` and `lockEntitled` are with the lock itself (App/Lock/AppLock.swift).
enum FeatureFlags {
    /// Circles talk to Supabase once `Config.supabaseURL` is filled in; until then they run on-device.
    static var remoteCircles: Bool { !Config.supabaseURL.isEmpty }
    /// Turned on by scripts/set_store_id.sh, once the page has the app's number in the App Store (INVITES.md):
    /// invitations then carry its link. Until then it is only of use to those who have the app.
    static let invitePage = false
}

enum Config {
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }
    static let supabaseURL = "https://tkgtyrobvittcgdgfrce.supabase.co"
    static let supabaseAnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRrZ3R5cm9idml0dGNnZGdmcmNlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1NjYyMjcsImV4cCI6MjExMjE0MjIyN30.gWhfpjrMoy9a645WKmkN14FvZHLdllxquZYY3T8_y9I"   // public anon key (safe to ship; RLS protects data)
    static let privacyURL = URL(string: "https://solry-me.github.io/khatmat-albait/privacy.html")!
    /// What an invitation's link opens (docs/join.html). The house's code follows it after a #.
    static let invitePageURL = URL(string: "https://solry-me.github.io/khatmat-albait/join.html")!
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let tanzilURL = URL(string: "https://tanzil.net")!
    static let inviteScheme = "khatmatalbait"
}
