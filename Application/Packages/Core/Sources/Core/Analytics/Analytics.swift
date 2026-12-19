import Foundation

/// Where the app's analytics go (PLANO-ANALYTICS §9). The features only know this protocol; the app target gives them
/// the Firebase one, and tests a `RecordingAnalytics`. Nothing personal is ever sent (PLANO-ANALYTICS §2).
public protocol Analytics: Sendable {
    func track(_ event: AnalyticsEvent)
    func set(_ property: AnalyticsUserProperty)
}

/// Sends nothing: previews, and any view model the app has not given analytics to.
public struct NoopAnalytics: Analytics {
    public init() {}
    public func track(_ event: AnalyticsEvent) {}
    public func set(_ property: AnalyticsUserProperty) {}
}

/// Keeps what it is given, for tests to check an action sent the right event.
public final class RecordingAnalytics: Analytics, @unchecked Sendable {
    private let lock = NSLock()
    private var _events: [AnalyticsEvent] = []
    private var _properties: [AnalyticsUserProperty] = []

    public init() {}

    public var events: [AnalyticsEvent] { lock.withLock { _events } }
    public var properties: [AnalyticsUserProperty] { lock.withLock { _properties } }
    public var eventNames: [String] { events.map(\.name) }

    public func track(_ event: AnalyticsEvent) { lock.withLock { _events.append(event) } }
    public func set(_ property: AnalyticsUserProperty) { lock.withLock { _properties.append(property) } }
}
