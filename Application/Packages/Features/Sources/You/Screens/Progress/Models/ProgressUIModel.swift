import Foundation

/// Progress (YOU-R04 to R07).
public struct ProgressUIModel: Equatable {
    var stats: [ProgressStat]
    var specialist: String
    var suggestionEyebrow: String
    var suggestionTitle: String
    var suggestionNote: String
    var suggestionStatusMessage: String?
    var suggestedCourseID: String?
    var cta: String?
    var level: ProgressLevel?
    var weekGoal: WeekGoalUIModel?
    var levelTitle = String(localized: "Your level", bundle: .module)
    var learnedTitle = String(localized: "Everything you’ve learned", bundle: .module)
    var weekGoalTitle = String(localized: "Weekly goal", bundle: .module)
    var fewerDaysText = String(localized: "Fewer days", bundle: .module)
    var moreDaysText = String(localized: "More days", bundle: .module)
    var allMonthsText = String(localized: "Every month and your streaks", bundle: .module)
    var specialistInText = String(localized: "Your expertise", bundle: .module)
}
