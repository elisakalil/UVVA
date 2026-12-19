import Foundation

/// The Summary (LEARN-R19).
struct LessonSummaryUIModel: Equatable {
    var toast: String
    /// "means “cheers” in French"
    var toastMeaning: String
    /// The note shown over the Summary: "Lesson complete +15 XP", in a review too (LEARN-R19a).
    var completion: String
    /// The XP the lesson gave, counted up on the Summary.
    var xp: Int = 0
    /// This lesson's place in the module, from 1, and the module's size: the module bar fills up to it.
    var order: Int = 1
    var total: Int = 1
    /// "2 of 6 lessons"
    var moduleProgress: String = ""
    var points: [String]
    /// "Next lesson" or "Module complete".
    var nextEyebrow: String
    var nextTitle: String
}
