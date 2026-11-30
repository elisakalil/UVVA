import Core
import Foundation

/// One card per case, in the fixed order of HOME-R01.
enum HomeCardModel: Equatable, Sendable {
    case header(greeting: String, hasUnread: Bool)
    /// The first card: "Where your glass has been" (HOME-R06).
    case glassMap(GlassMapCardModel)
    case friends(FriendsCardState)
    case continueLesson(CourseProgress)
    case changedMapCard(axis: PalateAxis, delta: Double)
    case learnShortcuts([HomeLessonSuggestion])
    case winesForPalate([PalateWineSuggestion])
    case chooseYourWine(WineList)

    enum FriendsCardState: Equatable, Sendable {
        case noFriends
        /// The friend whose palate is closest to the user's (HOME-R11).
        case hasMatch(friendID: String, name: String, compatibility: Int)
        case hasFriends(count: Int)
    }

    var kind: String {
        switch self {
        case .header: "header"
        case .glassMap: "glassMap"
        case .friends(.hasMatch): "friendMatch"
        case .friends: "friends"
        case .continueLesson: "continueLesson"
        case .changedMapCard: "changedMapCard"
        case .learnShortcuts: "learnShortcuts"
        case .winesForPalate: "winesForPalate"
        case .chooseYourWine: "chooseYourWine"
        }
    }
    
    var isHalfWidth: Bool {
        switch self {
        case .friends(.hasMatch), .friends(.hasFriends), .continueLesson, .changedMapCard: true
        default: false
        }
    }

    var spotlightID: String? {
        switch self {
        case .glassMap: HomeSpotlightID.glassMap
        // With friends, the match card comes first and takes the spotlight.
        case .friends(.hasFriends): nil
        case .friends: HomeSpotlightID.friends
        default: nil
        }
    }
}

struct PalateWineSuggestion: Equatable, Sendable {
    let wine: Wine
    let axis: PalateAxis
    let level: Level
    /// The wine's match with the user's map, 0…100, the same number as on its sheet (HOME-R22).
    let match: Int

    enum Level: Equatable, Sendable {
        case low, high

        private static let lowThreshold = 4.0
        private static let highThreshold = 7.0

        init?(_ score: Double) {
            if score <= Self.lowThreshold { self = .low }
            else if score >= Self.highThreshold { self = .high }
            else { return nil }
        }

        func matches(_ score: Double, target: Double) -> Bool {
            switch self {
            case .low:
                target < Self.lowThreshold ? score < Self.lowThreshold : score <= Self.lowThreshold
            case .high:
                score >= Self.highThreshold
            }
        }
    }
}
