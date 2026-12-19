import Foundation

/// The cover of a lesson (LEARN-R12).
struct LessonCoverUIModel: Equatable {
    /// The course title.
    var eyebrow: String
    /// "03"
    var number: String
    var title: String
    var subtitle: String
    var minutes: String
    var xp: String
    var steps: String
    var objectives: [String]
    var position: String = ""
    /// This lesson's place in the module, from 1, and how many lessons the module has: the path on the cover.
    var order: Int = 1
    var total: Int = 1
    /// "Lesson 2 of 6"
    var lessonOfTotal: String = ""
}
