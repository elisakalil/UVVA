import Foundation

/// What is known of the user, kept on every later event (PLANO-ANALYTICS §5.2). The app version, system, language
/// and country Firebase already adds.
public struct AnalyticsUserProperty: Sendable, Equatable {
    public let name: String
    public let value: String

    public static func hasMap(_ value: Bool) -> Self { .init(name: "has_map", value: value ? "true" : "false") }
    public static func friendsCount(_ count: Int) -> Self {
        .init(name: "friends_count", value: AnalyticsBucket.count(count))
    }
    public static func cellarCount(_ count: Int) -> Self {
        .init(name: "cellar_count", value: AnalyticsBucket.count(count))
    }
    public static func lessonsCompleted(_ count: Int) -> Self {
        .init(name: "lessons_completed", value: AnalyticsBucket.count(count))
    }
    public static func reminderOn(_ value: Bool) -> Self {
        .init(name: "reminder_on", value: value ? "true" : "false")
    }
}
