import Foundation

/// A Learn module or course: a step of The path, a grape or a region (LEARN-R01), with its lessons in order.
public struct Course: Identifiable, Equatable, Sendable {
    public var id: String
    public var kind: CourseKind
    /// The order inside its tab. Grapes: reds darkest first, then whites deepest first (LEARN-R08).
    public var order: Int
    public var title: String
    public var about: String
    /// Path only: "Learn x and y", at most two things the module teaches, for the Home's short shortcut (HOME-R18b).
    public var summary: String?
    /// Path only: Essentials, Intermediate, Advanced or Expert (LEARN-R10).
    public var level: String?
    /// Grape only: red or white.
    public var color: String?
    /// Grape: the countries it is known in. Region: its own country.
    public var countries: [String]
    /// Region only.
    public var countryCode: String?
    /// Grape only: other names for the same variety.
    public var aliases: [String]
    /// Region only: the grapes it grows.
    public var grapes: [String]
    public var lessons: [LessonSummary]

    public init(id: String, kind: CourseKind, order: Int, title: String, about: String, summary: String? = nil,
                level: String? = nil, color: String? = nil, countries: [String] = [], countryCode: String? = nil,
                grapes: [String] = [], aliases: [String] = [], lessons: [LessonSummary]) {
        self.id = id
        self.kind = kind
        self.order = order
        self.title = title
        self.about = about
        self.summary = summary
        self.level = level
        self.color = color
        self.countries = countries
        self.countryCode = countryCode
        self.grapes = grapes
        self.aliases = aliases
        self.lessons = lessons
    }

    /// LEARN-R20: 15 XP a lesson, no bonus.
    public var xp: Int { lessons.reduce(0) { $0 + $1.xp } }
    public var minutes: Int { lessons.reduce(0) { $0 + $1.minutes } }

    public func lesson(after lesson: LessonSummary) -> LessonSummary? {
        lessons.first { $0.order > lesson.order }
    }
}
