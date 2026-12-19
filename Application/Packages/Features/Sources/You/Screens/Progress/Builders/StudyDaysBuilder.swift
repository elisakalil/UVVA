import Core
import Foundation

/// The study days from the finished lessons. A lesson counts on the day it was first finished, in the learner's own
/// calendar and time zone.
struct StudyDaysBuilder {
    var now: Date = .now
    var calendar: Calendar = .current

    func build(from completed: [LessonProgress]) -> StudyDays {
        let days = Set(completed.compactMap { $0.completedAt.map { calendar.startOfDay(for: $0) } })
        let week = thisWeek(days)
        return StudyDays(count: days.count, currentStreak: currentStreak(days), longestStreak: longestStreak(days),
                         weekdays: weekdays(), months: months(days), thisWeek: week.days, todayIndex: week.today,
                         thisWeekDates: week.dates, studiedDates: days)
    }

    private func thisWeek(_ days: Set<Date>) -> (days: [Bool], today: Int, dates: [Date]) {
        let today = calendar.startOfDay(for: now)
        let offset = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
        guard let start = calendar.date(byAdding: .day, value: -offset, to: today) else { return ([], 0, []) }
        let dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        guard dates.count == 7 else { return ([], 0, []) }
        return (dates.map { days.contains($0) }, offset, dates)
    }

    private func currentStreak(_ days: Set<Date>) -> Int {
        let today = calendar.startOfDay(for: now)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
        // A streak that reached yesterday is still alive until today ends.
        var day = days.contains(today) ? today : yesterday
        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    private func longestStreak(_ days: Set<Date>) -> Int {
        var longest = 0
        var run = 0
        var last: Date?
        for day in days.sorted() {
            if let last, let next = calendar.date(byAdding: .day, value: 1, to: last), calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            longest = max(longest, run)
            last = day
        }
        return longest
    }

    private func weekdays() -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// Every month from the first study day to this one, newest first.
    private func months(_ days: Set<Date>) -> [StudyMonth] {
        guard let first = days.min(),
              var month = calendar.dateInterval(of: .month, for: first)?.start,
              let current = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        var months: [StudyMonth] = []
        while month <= current {
            months.append(studyMonth(month, days: days))
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return months.reversed()
    }

    private func studyMonth(_ start: Date, days: Set<Date>) -> StudyMonth {
        let dayCount = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        let weekday = calendar.component(.weekday, from: start)
        let studied = Set(days.filter { calendar.isDate($0, equalTo: start, toGranularity: .month) }
            .map { calendar.component(.day, from: $0) })
        let isCurrent = calendar.isDate(now, equalTo: start, toGranularity: .month)
        var format = Date.FormatStyle.dateTime.month(.wide).year()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        return StudyMonth(id: start, title: start.formatted(format),
                          leadingBlanks: (weekday - calendar.firstWeekday + 7) % 7, dayCount: dayCount,
                          studied: studied, today: isCurrent ? calendar.component(.day, from: now) : nil)
    }
}
