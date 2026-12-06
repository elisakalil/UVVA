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
    var certificateCourses: [String: Course] = [:]
    /// Every course of Learn (The Path, grapes, regions), kept from the last full read of the catalog.
    var catalogCourses: [Course] = []
    /// The courses the learner started or finished, for the XP and Ongoing sheets.
    var startedCourses: [String: Course] = [:]
    /// The modules opened or with a lesson begun (LearningActivity).
    var startedModuleIDs: Set<String> = []
    /// The modules finished: a certificate, a completion date or every lesson done.
    var completedModuleIDs: Set<String> = []
    /// The Cellar's wines with a verdict, Yes, Maybe or No (SHARED-R08).
    var tasted: [CellarEntry] = []
    /// FRI-R15b: the tables kept with "Save for later", newest first.
    var savedTables: [SavedTable] = []
}
