import Foundation

/// "Your level": where the learner is among the levels of The Path, one dot per level, as in a lesson.
struct ProgressLevel: Equatable {
    var name: String
    /// Every level, in order: Essential, Intermediate, Advanced, Expert.
    var levels: [String]
    /// The current level's place in `levels`; `levels.count` once The Path is done.
    var index: Int
    /// "6 of 8 modules · Next: Advanced", on the sheet.
    var line: String
    /// The level's modules: what is left, then what is done.
    var sheet: ProgressStat
}

/// "Weekly goal": the days studied this week, big like the counts; this week as a row of days, the studied ones
/// filled; and the goal itself, changed with − and +.
struct WeekGoalUIModel: Equatable {
    var goal: Int
    /// This week, from the calendar's first weekday.
    var days: [WeekGoalDay]
    /// "2".
    var value: String
    /// "of 3 days".
    var caption: String
    /// "3 days a week".
    var goalLabel: String
    var canDecrease: Bool
    var canIncrease: Bool
}

/// One day of "Weekly goal".
struct WeekGoalDay: Equatable, Identifiable {
    var id: Int
    /// "M".
    var initial: String
    var studied: Bool
    var isToday: Bool
    var isFuture: Bool
}
