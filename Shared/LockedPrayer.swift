#if LOCK      // App/Lock/AppLock.swift
import Foundation

/// A prayer the chosen apps lock for, as the app leaves it for the extensions: from its adhan until `end`. One that is
/// ticked is left out of the next list, and so the apps open.
struct LockedPrayer: Codable, Equatable {
    /// `PrayerSlot`'s own name; the extensions don't have WirdCore.
    var slot: String
    var start: Date
    var end: Date

    func holds(at now: Date) -> Bool { start <= now && now < end }

    /// When iOS wakes the monitor for a prayer, on the phone's own clock.
    struct Hours: Equatable {
        var start: DateComponents
        /// `spare` after the prayer's own end, of which iOS warns that long before: two calls to open the apps. With one,
        /// a call that never came, or came a minute early (hours it didn't let the monitor renew), left them locked until
        /// the next prayer.
        var end: DateComponents
        static let spare = 5        // minutes

        /// How it is remembered that iOS has these already.
        var mark: String {
            [start, end].map { "\($0.hour ?? 0):\($0.minute ?? 0):\($0.second ?? 0)" }.joined(separator: " ")
        }
    }

    /// Each prayer's next hours, by its slot: those running now, or the first still to come. Only hour, minute and
    /// second, asked for daily: with dates iOS calls unreliably (LOCK.md), and a chain of single days would end for good
    /// on the first day nobody touched the phone. The week's list says whether that day has a lock at all.
    static func hours(of prayers: [LockedPrayer], at now: Date, calendar: Calendar = .current) -> [String: Hours] {
        var next: [String: LockedPrayer] = [:]
        for prayer in prayers where prayer.end > now && prayer.start < next[prayer.slot]?.start ?? .distantFuture {
            next[prayer.slot] = prayer
        }
        func clock(_ date: Date) -> DateComponents { calendar.dateComponents([.hour, .minute, .second], from: date) }
        return next.mapValues { Hours(start: clock($0.start), end: clock($0.end.addingTimeInterval(TimeInterval(Hours.spare * 60)))) }
    }
}
#endif
