import Foundation

/// The user's choice to share usage data (PLANO-ANALYTICS §9.3). Off until the user turns it on: Firebase sends to
/// Google, and in Europe that asks for consent. Kept on the device.
@MainActor
public protocol AnalyticsConsent: AnyObject {
    var sharesUsageData: Bool { get }
    func setSharesUsageData(_ shares: Bool)
}

/// Kept in memory: previews and tests.
@MainActor
public final class InMemoryAnalyticsConsent: AnalyticsConsent {
    public private(set) var sharesUsageData: Bool

    public init(sharesUsageData: Bool = false) { self.sharesUsageData = sharesUsageData }

    public func setSharesUsageData(_ shares: Bool) { sharesUsageData = shares }
}
