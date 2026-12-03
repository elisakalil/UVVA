import Core

/// Data shared by the You screens; it contains no presentation or navigation logic.
struct YouContentModel {
    var profile: Profile?
    var map: PalateMap?
    var history: [MapChange] = []
    var reminder: Reminder?
    var recommendation: CourseRecommendation?
    var recommendationStatus: RecommendationStatus = .loading

    enum RecommendationStatus { case loading, ready, unavailable }
    var lessons: [String: LessonProgress] = [:]
    var certificates: [Certificate] = []
    var regionCatalog: [Course] = []
    var certificateCourses: [String: Course] = [:]
    /// The Cellar's wines with a verdict, Yes, Maybe or No (SHARED-R08).
    var tasted: [CellarEntry] = []
    /// FRI-R15b: the tables kept with "Save for later", newest first.
    var savedTables: [SavedTable] = []
}
