import Foundation

/// A parameter's value: Firebase takes text and numbers. A yes/no goes as text, so the console reads it.
public enum AnalyticsValue: Sendable, Equatable {
    case text(String)
    case number(Int)

    public static func flag(_ value: Bool) -> AnalyticsValue { .text(value ? "true" : "false") }
}

/// Counts go in ranges, never exact, so no one can be picked out by them (PLANO-ANALYTICS §5.1).
public enum AnalyticsBucket {
    /// `0`, `1`, `2-5`, `6-20`, `21+`.
    public static func count(_ value: Int) -> String {
        switch value {
        case ..<1: "0"
        case 1: "1"
        case 2...5: "2-5"
        case 6...20: "6-20"
        default: "21+"
        }
    }

    /// A match or score from 0 to 100, in steps of ten: `80-90`.
    public static func percent(_ value: Int) -> String {
        let clamped = min(max(value, 0), 99)
        let low = clamped / 10 * 10
        return "\(low)-\(low + 10)"
    }

    /// Seconds: `<30`, `30-60`, `1-3m`, `3-10m`, `10m+`.
    public static func duration(_ seconds: TimeInterval) -> String {
        switch seconds {
        case ..<30: "<30"
        case 30..<60: "30-60"
        case 60..<180: "1-3m"
        case 180..<600: "3-10m"
        default: "10m+"
        }
    }
}
