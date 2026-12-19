import DesignSystem
import Core
import Foundation

struct ProgressPresentationBuilder {
    var studyDays = StudyDaysBuilder()
    /// The days a week the learner chose to study.
    var weeklyGoal = 3
    static let goalRange = 1...7

    func build(from content: YouContentModel) -> ProgressUIModel {
        let lessons = content.lessons
        let certificates = Dictionary(grouping: content.certificates, by: \.courseID).compactMap { $0.value.first }
        let recommendation = content.recommendation
        let completed = lessons.values.filter(\.isCompleted)
        let stats = [
            stat(label: String(localized: "Grapes", bundle: .module), certificates: certificates.filter { $0.kind == .grape }, content: content),
            stat(label: String(localized: "Regions", bundle: .module), certificates: certificates.filter { $0.kind == .region }, content: content),
            stat(label: String(localized: "Modules", bundle: .module), certificates: certificates, content: content),
            xp(completed, courses: content.startedCourses),
            days(completed),
            ongoing(content)
        ]
        let module = recommendation?.course
        let studied = certificates.compactMap { content.certificateCourses[$0.courseID] }
        var model = ProgressUIModel(
            stats: stats,
            specialist: SpecialistReading().text(completed: studied, catalog: content.catalogCourses),
            suggestionEyebrow: String(localized: "A course for you", bundle: .module),
            suggestionTitle: module?.title ?? "",
            suggestionNote: module.map { String(localized: "\($0.lessonCount) lessons · \($0.minutes) min", bundle: .module) } ?? "",
            suggestionStatusMessage: recommendation == nil ? emptySuggestion(content.recommendationStatus) : nil,
            suggestedCourseID: module?.id,
            cta: module != nil ? String(localized: "Start the course", bundle: .module)
                : (content.recommendationStatus == .unavailable ? String(localized: "Explore Learn", bundle: .module) : nil)
        )
        model.level = LevelReading().build(path: content.catalogCourses.filter { $0.kind == .path },
                                           completed: content.completedModuleIDs.union(certificates.map(\.courseID)),
                                           lessonsDone: Set(completed.map(\.lessonID)))
        model.weekGoal = weekGoal(studyDays.build(from: completed), tasted: content.tasted)
        return model
    }

    private func weekGoal(_ days: StudyDays, tasted: [CellarEntry]) -> WeekGoalUIModel? {
        guard days.thisWeek.count == 7, days.thisWeekDates.count == 7 else { return nil }
        let calendar = studyDays.calendar
        let today = calendar.startOfDay(for: studyDays.now)
        // The newest photographed wine of each day, to fill that day's tile.
        let photos = Dictionary(tasted.compactMap { entry in
            entry.photoFront.map { (calendar.startOfDay(for: entry.createdAt), (entry.createdAt, $0)) }
        }, uniquingKeysWith: { $0.0 >= $1.0 ? $0 : $1 }).mapValues(\.1)
        let names = calendar.shortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let shortNames = Array(names[first...] + names[..<first])
            .map { $0.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) }
        let week = Set(days.thisWeekDates)

        func tile(_ date: Date, id: Int, otherMonth: Bool = false) -> WeekGoalDay {
            let column = (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
            let number = calendar.component(.day, from: date)
            let studied = days.studiedDates.contains(date)
            return WeekGoalDay(id: id, initial: days.weekdays.indices.contains(column) ? days.weekdays[column] : "",
                               name: shortNames.indices.contains(column) ? shortNames[column] : "",
                               number: "\(number)", studied: studied, photo: studied ? photos[date] : nil,
                               grape: (number - 1) % UVVAIllustration.grapeCount + 1,
                               isToday: date == today, isFuture: date > today,
                               inThisWeek: week.contains(date), otherMonth: otherMonth)
        }

        let goal = min(max(weeklyGoal, Self.goalRange.lowerBound), Self.goalRange.upperBound)
        let studied = days.thisWeek.filter { $0 }.count
        let caption = goal == 1 ? String(localized: "of 1 day", bundle: .module)
            : String(localized: "of \(goal) days", bundle: .module)
        let month = monthCells(today: today, week: week, tile: tile)
        var format = Date.FormatStyle.dateTime.month(.wide)
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        return WeekGoalUIModel(goal: goal, days: days.thisWeekDates.enumerated().map { tile($1, id: $0) },
                               value: "\(studied)", caption: caption,
                               goalLabel: String(localized: "\(goal) days a week", bundle: .module),
                               canDecrease: goal > Self.goalRange.lowerBound, canIncrease: goal < Self.goalRange.upperBound,
                               reached: studied >= goal,
                               monthTitle: today.formatted(format).lowercased(), weekdays: shortNames, cells: month)
    }

    /// This month in whole weeks: blanks before day 1 and after the last day, except the days of this week, which are
    /// always shown, so the week the goal counts is whole even when it crosses into another month.
    private func monthCells(today: Date, week: Set<Date>,
                            tile: (Date, Int, Bool) -> WeekGoalDay) -> [WeekGoalDay?] {
        let calendar = studyDays.calendar
        guard let interval = calendar.dateInterval(of: .month, for: today),
              let dayCount = calendar.range(of: .day, in: .month, for: today)?.count else { return [] }
        let start = interval.start
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let total = Int((Double(leading + dayCount) / 7).rounded(.up)) * 7
        return (0..<total).map { index in
            guard let date = calendar.date(byAdding: .day, value: index - leading, to: start) else { return nil }
            let inMonth = (leading..<(leading + dayCount)).contains(index)
            guard inMonth || week.contains(date) else { return nil }
            return tile(date, index, !inMonth)
        }
    }

    private func emptySuggestion(_ status: YouContentModel.RecommendationStatus) -> String? {
        switch status {
        case .loading: nil
        case .ready: String(localized: "There are no new course suggestions right now.", bundle: .module)
        case .unavailable: String(localized: "Your course suggestion is temporarily unavailable.", bundle: .module)
        }
    }

    /// Every lesson that earned XP, oldest first to add up the running total, then shown newest first.
    private func xp(_ completed: [LessonProgress], courses: [String: Course]) -> ProgressStat {
        let earned = completed.filter { $0.xp > 0 }.sorted {
            let lhs = $0.completedAt ?? $0.lastOpenedAt
            let rhs = $1.completedAt ?? $1.lastOpenedAt
            return lhs == rhs ? $0.lessonID < $1.lessonID : lhs < rhs
        }
        var total = 0
        let timeline = earned.map { progress -> ProgressTimelineEntry in
            total += progress.xp
            let course = courses[progress.courseID]
            let lesson = course?.lessons.first { $0.id == progress.lessonID }
            return ProgressTimelineEntry(id: progress.lessonID, date: progress.completedAt ?? progress.lastOpenedAt,
                                         lesson: lesson?.title ?? String(localized: "A lesson", bundle: .module),
                                         course: course?.title ?? "", xp: progress.xp, total: total)
        }
        return ProgressStat(value: "\(total)", label: String(localized: "XP", bundle: .module), timeline: timeline.reversed())
    }

    /// The modules begun and not finished, the one most recently studied first. Each opens its module. The certificates
    /// have their own place in Settings, and their count was the Modules count again.
    private func ongoing(_ content: YouContentModel) -> ProgressStat {
        let lastStudied = Dictionary(content.lessons.values.map { ($0.courseID, $0.lastOpenedAt) }, uniquingKeysWith: max)
        let courses = content.startedModuleIDs.subtracting(content.completedModuleIDs)
            .compactMap { content.startedCourses[$0] }
            .filter { !$0.lessons.isEmpty }
            .sorted {
                let lhs = lastStudied[$0.id] ?? .distantPast
                let rhs = lastStudied[$1.id] ?? .distantPast
                return lhs == rhs ? $0.id < $1.id : lhs > rhs
            }
        let items = courses.map { course -> ProgressStatItem in
            let done = course.lessons.filter { content.lessons[$0.id]?.isCompleted == true }.count
            let group = switch course.kind {
            case .path: String(localized: "The Path", bundle: .module)
            case .grape: String(localized: "Grapes", bundle: .module)
            case .region: String(localized: "Regions", bundle: .module)
            }
            return ProgressStatItem(id: course.id, title: course.title,
                                    detail: String(localized: "\(done) of \(course.lessons.count) lessons", bundle: .module),
                                    group: group, chips: [], courseID: course.id)
        }
        return ProgressStat(value: "\(items.count)", label: String(localized: "Ongoing", bundle: .module), items: items)
    }

    /// The days with a finished lesson, in place of the tasted bottles, which the Home's map already shows.
    private func days(_ completed: [LessonProgress]) -> ProgressStat {
        let days = studyDays.build(from: completed)
        return ProgressStat(value: "\(days.count)", label: String(localized: "Days", bundle: .module), studyDays: days)
    }

    private func stat(label: String, certificates: [Certificate], content: YouContentModel) -> ProgressStat {
        let items: [ProgressStatItem] = certificates.map { certificate -> ProgressStatItem in
            let course = content.certificateCourses[certificate.courseID]
            let countries = course?.countries ?? []
            let group: String
            var chips: [String]
            switch certificate.kind {
            case .grape:
                switch course?.color {
                case "red": group = String(localized: "Red grapes", bundle: .module)
                case "white": group = String(localized: "White grapes", bundle: .module)
                default: group = String(localized: "Grapes", bundle: .module)
                }
                chips = countries
            case .region:
                group = countries.first ?? String(localized: "Regions", bundle: .module)
                chips = course?.grapes ?? []
            case .path:
                group = String(localized: "The Path", bundle: .module)
                chips = [course?.level].compactMap { $0 }
            case nil:
                group = String(localized: "Other modules", bundle: .module)
                chips = []
            }
            if let course, !course.lessons.isEmpty {
                chips.append(String(localized: "\(course.lessons.count) lessons · \(course.minutes) min", bundle: .module))
            }
            return ProgressStatItem(id: certificate.courseID, title: course?.title ?? certificate.courseID,
                                    detail: course?.about ?? "", group: group, chips: chips)
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        return ProgressStat(value: "\(items.count)", label: label, items: items)
    }
}
