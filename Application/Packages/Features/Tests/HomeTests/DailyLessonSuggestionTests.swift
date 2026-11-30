import Core
import Foundation
import Testing
@testable import Home

struct DailyLessonSuggestionTests {
    private let builder = HomeCardsBuilder(calendar: Calendar(identifier: .gregorian))
    private let day = Date(timeIntervalSince1970: 1_800_014_400)

    private func model() -> HomeContentModel {
        var model = HomeContentModel.full
        model.lessonCatalog = [CourseKind.region, .grape, .path].enumerated().flatMap { index, kind in
            (0..<3).map { variant in
            let id = "course-\(index)-\(variant)"
            return Course(id: id, kind: kind, order: index, title: id, about: "", lessons: (1...12).map {
                LessonSummary(id: "\(id)-\($0)", courseID: id, order: $0, title: "Lesson \($0)",
                              subtitle: "", xp: 15, minutes: 3, isReview: false, objectives: [])
            })
            }
        }
        return model
    }

    @Test func sameDayAndReorderedCatalogKeepExactLessons() {
        var model = model()
        let morning = builder.dailyLessons(model, now: day)
        model.lessonCatalog.reverse()
        let evening = builder.dailyLessons(model, now: day.addingTimeInterval(60))
        #expect(morning == evening)
        #expect(morning.count == 3)
        #expect(Set(morning.map(\.lesson.id)).count == 3)
    }

    @Test func completedLessonsAreExcludedAndExhaustedCategoriesDisappear() {
        var model = model()
        for completed in model.lessonCatalog.filter({ $0.kind == .region }) {
            model.modules[completed.id] = ModuleProgress(courseID: completed.id, state: completed.lessons.count, lastOpenedAt: day)
            for lesson in completed.lessons {
                model.lessonProgress[lesson.id] = LessonProgress(lessonID: lesson.id, courseID: completed.id,
                                                               completedAt: day, lastOpenedAt: day)
            }
        }
        let suggestions = builder.dailyLessons(model, now: day)
        #expect(suggestions.count == 2)
        #expect(suggestions.allSatisfy { $0.course.kind != .region })
        #expect(suggestions.allSatisfy { model.lessonProgress[$0.lesson.id]?.isCompleted != true })
    }

    @Test func dailyPicksVaryAndAlwaysResolveToCatalogLessons() {
        let model = model()
        let picks = (0..<14).map { offset in
            builder.dailyLessons(model, now: day.addingTimeInterval(Double(offset) * 86400))
        }
        #expect(Set(picks.flatMap { $0.map(\.lesson.id) }).count > 3)
        for pick in picks.flatMap({ $0 }) {
            #expect(model.lessonCatalog.contains { $0.id == pick.course.id && $0.lessons.contains(pick.lesson) })
        }
    }

    @Test func moduleReviewsAreNeverSuggested() {
        var model = model()
        for courseIndex in model.lessonCatalog.indices {
            for lessonIndex in model.lessonCatalog[courseIndex].lessons.indices {
                model.lessonCatalog[courseIndex].lessons[lessonIndex].isReview = true
            }
        }
        #expect(builder.dailyLessons(model, now: day).isEmpty)
    }

    @Test func noCatalogProducesNoSuggestions() {
        #expect(builder.dailyLessons(.full, now: day).isEmpty)
    }
    @Test func regionSuggestion_usesPersistedStatePlusOne() {
        var model = model()
        for course in model.lessonCatalog where course.kind == .region {
            model.modules[course.id] = ModuleProgress(courseID: course.id, state: 2, lastOpenedAt: day)
        }
        let region = builder.dailyLessons(model, now: day).first { $0.course.kind == .region }
        #expect(region?.lesson.order == 3)
    }

    // MARK: HOME-R18a · De onde vem a casta

    private func region(_ id: String, _ title: String, _ country: String, order: Int, grapes: [String]) -> Course {
        Course(id: id, kind: .region, order: order, title: title, about: "", countries: [country], grapes: grapes, lessons: [])
    }

    @Test func HOME_R18a_theGrapeComesFrom_theRegionThatListsItFirst_inItsFirstCountry() {
        let tempranillo = Course(id: "grape-tempranillo", kind: .grape, order: 1, title: "Tempranillo", about: "",
                                 countries: ["Spain", "Portugal"], lessons: [])
        let regions = [
            region("region-pt-douro", "Douro", "Portugal", order: 1, grapes: ["Tempranillo"]),
            region("region-es-priorat", "Priorat", "Spain", order: 2, grapes: ["Garnacha", "Tempranillo"]),
            region("region-es-ribera", "Ribera del Duero", "Spain", order: 4, grapes: ["Tempranillo"]),
            region("region-es-rioja", "Rioja", "Spain", order: 3, grapes: ["Tempranillo", "Garnacha"])
        ]
        let origin = GrapeOrigin(grape: tempranillo, regions: regions)
        #expect(origin == GrapeOrigin(region: "Rioja", country: "Spain"))
        #expect(origin.map(HomeResourcesUIModel().grapeOriginText) == "A grape from Rioja, in Spain")
    }

    @Test func HOME_R18a_anAlias_findsTheRegion_andNoRegion_leavesTheCountry() {
        let grenache = Course(id: "grape-grenache", kind: .grape, order: 1, title: "Grenache", about: "",
                              countries: ["Spain"], aliases: ["Garnacha"], lessons: [])
        #expect(GrapeOrigin(grape: grenache, regions: [region("region-es-priorat", "Priorat", "Spain", order: 1, grapes: ["garnacha"])])
                == GrapeOrigin(region: "Priorat", country: "Spain"))
        let trebbiano = Course(id: "grape-trebbiano", kind: .grape, order: 1, title: "Trebbiano", about: "",
                               countries: ["Italy", "France"], lessons: [])
        let origin = GrapeOrigin(grape: trebbiano, regions: [])
        #expect(origin == GrapeOrigin(region: nil, country: "Italy"))
        #expect(origin.map(HomeResourcesUIModel().grapeOriginText) == "A grape from Italy")
        let unknown = Course(id: "grape-x", kind: .grape, order: 1, title: "X", about: "", lessons: [])
        #expect(GrapeOrigin(grape: unknown, regions: []) == nil)
    }

    // MARK: HOME-R18b · Um módulo da trilha

    @Test func HOME_R18b_thePathShortcut_showsTheModule_withItsSummary() {
        let lesson = LessonSummary(id: "path-28-l01", courseID: "path-28", order: 1, title: "Cork taint",
                                   subtitle: "The musty fault", xp: 15, minutes: 3, isReview: false, objectives: [])
        let module = Course(id: "path-28", kind: .path, order: 28, title: "Faults and quality",
                            about: "How to tell a faulty wine from one you simply don't like, and how to judge quality.",
                            summary: "Learn to spot faults and judge quality", lessons: [lesson])
        let suggestion = HomeLessonSuggestion(course: module, lesson: lesson)
        #expect(HomeResourcesUIModel().learnShortcutSubtitle(suggestion) == "Learn to spot faults and judge quality")
        var noSummary = suggestion
        noSummary.course.summary = nil
        #expect(HomeResourcesUIModel().learnShortcutSubtitle(noSummary)
            == "How to tell a faulty wine from one you simply don't like, and how to judge quality.")
        var bare = noSummary
        bare.course.about = ""
        #expect(HomeResourcesUIModel().learnShortcutSubtitle(bare) == "The musty fault")
    }
}
