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
    /// How far the current level is, 0...1, by its lessons: the bar grows a little with each one.
    var fraction: Double = 0
    /// "12 of 30 lessons in this level", under the level's name.
    var lessonsLine: String = ""
    /// The level's modules: what is left, then what is done.
    var sheet: ProgressStat
}

/// "Weekly goal": the days studied this week, big like the counts, with a check once the goal is met; this month as
/// a photo recap, tiles in a fine grid, the studied ones filled with the day's wine or a grape and this week's row
/// outlined; and the goal itself, changed with − and +.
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
    /// The goal is met this week.
    var reached: Bool
    /// "december", over the calendar.
    var monthTitle: String
    /// "mon" … "sun", from the calendar's first weekday.
    var weekdays: [String]
    /// This month in rows of seven; nil is a blank.
    var cells: [WeekGoalDay?]
}

/// One day of "Weekly goal".
struct WeekGoalDay: Equatable, Identifiable {
    var id: Int
    /// "M".
    var initial: String
    /// "mon", over the tile.
    var name: String
    /// The day of the month, "14", in the tile's corner.
    var number: String
    var studied: Bool
    /// A studied day: the label of a wine tasted that day, when it was photographed.
    var photo: Data?
    /// A studied day without a photo: which engraved bunch fills the tile, 1...7.
    var grape: Int
    var isToday: Bool
    var isFuture: Bool
    /// One of the days the goal counts: its row is outlined.
    var inThisWeek: Bool = false
    /// A day of this week that falls in the month before or after.
    var otherMonth: Bool = false
}
