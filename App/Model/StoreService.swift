import Foundation
import Observation
import StoreKit
import WirdCore

/// StoreKit 2 subscriptions. Prices come from App Store Connect (or Products.storekit when run
/// from Xcode). RevenueCat can wrap this later for price tests without changing the paywall.
@MainActor
@Observable
final class StoreService {
    static let yearlyID = "app.khatmatalbait.plus.yearly"
    static let monthlyID = "app.khatmatalbait.plus.monthly"
    static let productIDs = [yearlyID, monthlyID]

    private(set) var products: [Product] = []
    /// The App Store's last answer, kept between launches: a subscriber's first screens are drawn before the next.
    private(set) var hasPlus: Bool
    private static let hadPlus = "plus"
    /// When Plus stops, once it has been cancelled (`PlusStanding.stops`); kept the same way. The lock has to know it with
    /// the app closed: someone who had cancelled stayed locked until they opened an app they had left.
    private(set) var stops: Date?
    private static let plusStops = "plusStops"
    private(set) var trialEligible = false
    private(set) var trialDuration: String?
    private(set) var trialHasReminderWindow = false
    /// Installed by AppModel so every entitlement path persists and schedules the trial.
    var onTrialChanged: ((Date?) async -> Void)?
    private(set) var isLoading = false
    /// What to say under the button: why there is no price, or how a purchase ended.
    var lastError: String? = nil

    @ObservationIgnored private var updates: Task<Void, Never>? = nil

    init() {
        hasPlus = ScreenshotMode.screen == nil && UserDefaults.standard.bool(forKey: Self.hadPlus)
        stops = ScreenshotMode.screen == nil ? UserDefaults.standard.object(forKey: Self.plusStops) as? Date : nil
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlements()
            }
        }
        // Without waiting for the prices, which a bad line can hold up for a minute.
        Task { [weak self] in await self?.refreshEntitlements() }
    }

    /// A copy put on a phone by hand, with no App Store behind it (`TEST_COPY`, set only by that build): it
    /// shows the planned prices, so the pages about Plus can be judged as buyers will see them.
    static let isTestCopy: Bool = {
        #if TEST_COPY
        return true
        #else
        return false
        #endif
    }()
    static var showsDemoPrices: Bool { ScreenshotMode.screen != nil || isTestCopy }
    /// "paywall-price-egypt", "paywall-price-dollars": the page with prices as long as they come elsewhere (Kuwait,
    /// Jordan and Morocco are billed in dollars).
    static var demoPrices: (yearly: String, monthly: String, perMonth: String) {
        let screen = ScreenshotMode.screen ?? ""
        if screen.contains("-egypt") { return ("٣٤٩٫٩٩ ج.م.", "٩٩٫٩٩ ج.م.", "٢٩٫١٧ ج.م.") }
        if screen.contains("-dollars") { return ("US$24.99", "US$6.99", "US$2.08") }
        return ("٩٩ ر.س", "٢٩ ر.س", "٨٫٢٥ ر.س")
    }

    var yearly: Product? { products.first { $0.id == Self.yearlyID } }
    var monthly: Product? { products.first { $0.id == Self.monthlyID } }

    var offersTrial: Bool { Self.showsDemoPrices || (trialEligible && trialDuration != nil) }
    /// A week: the day the khatmah ends can be told only after three days of reading, so a shorter trial would end as
    /// it appears. The App Store's own offer decides once it is loaded.
    var trialLength: String { trialDuration ?? Copy.Common.days(7) }
    private(set) var trialDays = 7
    var showsTrialReminder: Bool { ScreenshotMode.screen != nil || trialHasReminderWindow }

    /// When the prices here were asked for, and in which country's App Store.
    @ObservationIgnored private var pricedAt: Date?
    @ObservationIgnored private var storefront: String?

    func load(force: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        lastError = nil
        // The page must say what Apple will charge, and the app can stay open for days, over a price that changed or a
        // move to another country's App Store.
        let country = await Storefront.current?.id
        let moved = country != nil && storefront != nil && country != storefront
        let recent = pricedAt.map { (0..<3600).contains(Date.now.timeIntervalSince($0)) } ?? false
        if !force, !moved, recent, products.count == Self.productIDs.count { await updateTrial(products); return }
        // Another country's prices are wrong from the start; the same store's of an hour ago are the best there are.
        if moved { products = [] }
        do {
            let found = try await Product.products(for: Self.productIDs)
            // The trial first: for an instant the page said the year is charged today.
            await updateTrial(found)
            products = found
            pricedAt = .now
            storefront = country
        } catch {}
        if products.isEmpty { lastError = Copy.Paywall.storeUnavailable }
        await refreshEntitlements()
    }

    /// One at a time, and the last one asked for decides: begun before a purchase and ending after it, an older
    /// answer took Plus away again.
    @ObservationIgnored private let queue = RebuildQueue()

    func refreshEntitlements() async {
        await queue.run { [weak self] in await self?.readEntitlements() }
    }

    private func readEntitlements() async {
        var held: [PlusPurchase] = [], group: String?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, Self.productIDs.contains(t.productID) else { continue }
            let trial = t.offerType == .introductory
            group = t.subscriptionGroupID ?? group
            held.append(PlusPurchase(expires: t.expirationDate, revoked: t.revocationDate != nil, freeTrial: trial))
        }
        // At once: whether it goes on can take the App Store a while to say.
        let active = PlusStanding(held, now: .now).active
        if hasPlus != active { hasPlus = active }
        if ScreenshotMode.screen == nil { UserDefaults.standard.set(active, forKey: Self.hadPlus) }
        if let group, let renews = await renews(group) {
            for i in held.indices { held[i].renews = renews }
        }
        let standing = PlusStanding(held, now: .now)
        stops = standing.stops
        if ScreenshotMode.screen == nil { UserDefaults.standard.set(stops, forKey: Self.plusStops) }
        await onTrialChanged?(standing.trialEnds)
    }

    /// Whether the subscription running now goes on by itself. Nil when the App Store can't say.
    private func renews(_ group: String) async -> Bool? {
        guard let statuses = try? await Product.SubscriptionInfo.status(for: group) else { return nil }
        for status in statuses where status.state == .subscribed || status.state == .inGracePeriod {
            if case .verified(let info) = status.renewalInfo { return info.willAutoRenew }
        }
        return nil
    }

    /// Returns true when the purchase went through. Otherwise `lastError` says why, unless it was called off.
    func purchase(_ product: Product) async -> Bool {
        lastError = nil
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                // Paid for, perhaps, so not «try again»: restoring asks the App Store once more.
                guard case .verified(let t) = verification else { lastError = Copy.Paywall.unverified; return false }
                await t.finish()
                await refreshEntitlements()
                let isTrial = t.offerType == .introductory
                Analytics.track(isTrial ? .trialStarted : .purchase, ["product": product.id])
                return true
            case .pending:
                // A parent's approval, or the bank's. The button just came back, as if nothing had been pressed.
                lastError = Copy.Paywall.waitingApproval
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = Self.words(for: error)
            return false
        }
    }

    /// Returns true when there is a subscription to go on with. Otherwise `lastError` says so, unless it was
    /// called off at the password.
    func restore() async -> Bool {
        lastError = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            await updateTrial(products)
            if !hasPlus { lastError = Copy.Paywall.nothingToRestore }
            return hasPlus
        } catch {
            lastError = Self.words(for: error)
            return false
        }
    }

    /// A subscription that ended for want of a payment, which the App Store goes on trying to take for up to 60 days.
    func isStillTryingToCharge() async -> Bool {
        guard let group = (yearly ?? monthly)?.subscription?.subscriptionGroupID,
              let statuses = try? await Product.SubscriptionInfo.status(for: group) else { return false }
        return statuses.contains { $0.state == .inBillingRetryPeriod }
    }

    /// Our words: the system's are for developers («Unable to Complete Request»). None when it was called off.
    private static func words(for error: Error) -> String? {
        if let error = error as? StoreKitError {
            switch error {
            case .userCancelled: return nil
            case .networkError: return Copy.Paywall.storeUnavailable
            default: return Copy.Paywall.purchaseFailed
            }
        }
        if let error = error as? Product.PurchaseError, case .purchaseNotAllowed = error { return Copy.Paywall.notAllowed }
        return Copy.Paywall.purchaseFailed
    }

    /// The yearly plan's free trial among `products`, and whether this person can still have it.
    private func updateTrial(_ products: [Product]) async {
        guard let plan = products.first(where: { $0.id == Self.yearlyID })?.subscription,
              let offer = plan.introductoryOffer, offer.paymentMode == .freeTrial else {
            trialEligible = false
            trialDuration = nil
            trialHasReminderWindow = false
            return
        }
        trialEligible = await plan.isEligibleForIntroOffer
        let value = offer.period.value * offer.periodCount
        trialHasReminderWindow = offer.period.unit != .day || value > 2
        switch offer.period.unit {
        case .day: trialDuration = Copy.Common.days(value); trialDays = value
        // One week is said in days, as its steps are.
        case .week: trialDuration = value == 1 ? Copy.Common.days(7) : Copy.Paywall.trialWeeks(value); trialDays = value * 7
        case .month: trialDuration = Copy.Paywall.trialMonths(value); trialDays = value * 30
        case .year: trialDuration = Copy.Paywall.trialYears(value); trialDays = value * 365
        @unknown default: trialDuration = nil
        }
    }
}
