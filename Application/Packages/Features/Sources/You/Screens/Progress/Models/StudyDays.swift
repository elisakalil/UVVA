import Foundation

/// The days the learner finished at least one lesson: the streaks and a calendar of every month since the first one.
struct StudyDays: Equatable {
    var count: Int
    /// Days in a row up to today, or up to yesterday while today is still open.
    var currentStreak: Int
    var longestStreak: Int
    /// The weekday initials, starting on the calendar's first weekday.
    var weekdays: [String]
    /// Newest first.
    var months: [StudyMonth]
    /// This week, from the calendar's first weekday: whether each day had a finished lesson.
    var thisWeek: [Bool] = []
    /// Today's place in `thisWeek`.
    var todayIndex: Int = 0
    /// This week's days, at the start of each, in the same order as `thisWeek`.
    var thisWeekDates: [Date] = []
    /// Every day with a finished lesson, at the start of the day.
    var studiedDates: Set<Date> = []
}

struct StudyMonth: Equatable, Identifiable {
    /// The first day of the month.
    var id: Date
    var title: String
    /// Empty cells before day 1, so day 1 falls under its weekday.
    var leadingBlanks: Int
    var dayCount: Int
    /// The days of the month with a finished lesson, from 1.
    var studied: Set<Int>
    /// Today's day number, when this is the current month.
    var today: Int?
}
