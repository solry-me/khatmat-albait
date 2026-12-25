import Foundation

/// A subscription to Plus as the App Store tells of it, without StoreKit, so that what the app makes of it is
/// tested on Linux. `StoreService` fills it in.
public struct PlusPurchase: Equatable, Sendable {
    public var expires: Date?
    /// Refunded, or taken back.
    public var revoked: Bool
    public var freeTrial: Bool
    /// It goes on by itself when its time is up. Nil when the App Store couldn't say.
    public var renews: Bool?

    public init(expires: Date?, revoked: Bool = false, freeTrial: Bool = false, renews: Bool? = nil) {
        self.expires = expires; self.revoked = revoked; self.freeTrial = freeTrial; self.renews = renews
    }
}

/// What the subscriptions the App Store still honours add up to.
public struct PlusStanding: Equatable, Sendable {
    /// Plus is on. A date gone by doesn't end it here: the App Store leaves out what has expired, and what it keeps
    /// past its date is in its grace period, while a payment is tried again.
    public let active: Bool
    /// When a free trial turns into a charge, which is what its reminder is for. Nil once it has been cancelled:
    /// whoever cancelled on the first day was told five days later how to cancel.
    public let trialEnds: Date?
    /// When Plus stops, once every purchase is known not to renew. Nil while one goes on by itself, or nobody can say:
    /// whoever pays is never cut off for a question the App Store left open.
    public let stops: Date?

    public init(_ purchases: [PlusPurchase], now: Date) {
        let held = purchases.filter { !$0.revoked }
        active = !held.isEmpty
        trialEnds = held.filter { $0.freeTrial && $0.renews != false }.compactMap(\.expires).filter { $0 > now }.max()
        let ends = held.compactMap { $0.renews == false ? $0.expires : nil }
        stops = !held.isEmpty && ends.count == held.count ? ends.max() : nil
    }
}
