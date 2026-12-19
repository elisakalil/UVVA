import Combine
import Core
import DesignSystem
import Foundation
import Testing
import UIKit
@testable import You

@MainActor
struct YouViewModelTests {
    let elisa = Profile(id: "u1", authProvider: .apple, authUserID: "a1", firstName: "Elisa", phone: "+351912345678")
    /// Where a fruit value sits on the ruler, as the map is shown (QUIZ-R05).
    private func position(_ fruit: Double) -> Double { WineRuler.position(of: fruit, on: .fruit) }

    let quiz = MapChange(date: Date(timeIntervalSince1970: 1_790_000_000), cause: .quiz,
                         values: [.acidity: 7, .fruit: 6, .body: 5, .sweetness: 1])

    final class Actions {
        var log: [String] = []
    }

    private func make(profiles: ProfilesSpy? = nil, social: SocialSpy = SocialSpy(), reminders: RemindersSpy = RemindersSpy(),
                      history: [MapChange]? = nil, learning: LearningStub = LearningStub(),
                      actions: Actions = Actions(), courses: CoursesStub = CoursesStub(),
                      cellar: CellarStub = CellarStub(), saved: [SavedTable] = []) async -> YouViewModel {
        let viewModel = YouFactory(profiles: profiles ?? ProfilesSpy(elisa), maps: MapsStub(history: history ?? [quiz]),
                                     catalog: CatalogStub(), courses: courses, learning: learning, social: social,
                                     reminders: reminders, scheduler: reminders, cellar: cellar,
                                     friends: SavedTablesStub(saved: saved))
            .makeViewModel(coordinator: YouCoordinator(
                                     onRedoMap: { actions.log.append("redo") }, onOpenLearn: { actions.log.append("learn") },
                                     onOpenCourse: { actions.log.append("course \($0)") },
                                     onOpenCertificate: { actions.log.append("certificate \($0)") },
                                     onOpenTable: { actions.log.append("table \($0)") },
                                     onSignOut: { actions.log.append("signOut") },
                                     onAccountDeleted: { actions.log.append("deleted") }))
        await viewModel.load()
        return viewModel
    }

    // MARK: YOU-R01 · Header

    @Test func YOU_R01_header_showsNameAndSignature_withoutHandle() async {
        let header = await make().uiModel.header
        #expect(header.name == "Elisa")
        #expect(header.signature == "ACIDITY · FRUIT · BODY")
        #expect(!header.name.contains("@") && !header.signature.contains("@"))
    }

    // MARK: YOU-R02, R04, R07 · Progress

    @Test func YOU_R02_opensOnProgress() async {
        #expect(await make().tab == .progress)
    }

    @Test func YOU_R03_homeCard_opensMapAtOverTime_once() async {
        let viewModel = await make()
        viewModel.showMapHistory()
        #expect(viewModel.tab == .map)
        #expect(viewModel.uiModel.focusesMapHistory)
        viewModel.mapHistoryShown()
        #expect(viewModel.tab == .map)
        #expect(!viewModel.uiModel.focusesMapHistory)
    }

    @Test func YOU_R03_choosingATab_dropsTheRequest() async {
        let viewModel = await make()
        viewModel.showMapHistory()
        viewModel.selectTab(.map)
        #expect(!viewModel.uiModel.focusesMapHistory)
    }

    @Test func YOU_R04_twoGrapesOneRegion_andLessonsCountedOnce() async {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let learning = LearningStub(
            lessons: (1...3).map { LessonProgress(lessonID: "grape-tannat-l0\($0)", courseID: "grape-tannat", currentStep: 5,
                                                  completedAt: day, lastOpenedAt: day, xp: 15) }
                + [LessonProgress(lessonID: "path-01-l01", courseID: "path-01", currentStep: 2, lastOpenedAt: day)],
            earned: [Certificate(courseID: "grape-tannat", date: day), Certificate(courseID: "grape-malbec", date: day),
                     Certificate(courseID: "region-pt-douro", date: day)])
        let viewModel = await make(learning: learning)
        // Ongoing is 0: the stub's courses have no lessons, so path-01 has nothing to show.
        #expect(viewModel.progress.uiModel.stats.map(\.value) == ["2", "1", "3", "45", "1", "0"])
        #expect(viewModel.settings.uiModel.certificates == "3")
        #expect(viewModel.settings.certificates.uiModel.rows.map(\.title) == ["Tannat", "Tannat", "Tannat"])
    }

    @Test func YOU_R07_startTheCourse_opensThePathsFirstModule() async {
        let actions = Actions()
        let viewModel = await make(actions: actions)
        // Child callbacks read the parent's model; keep its owner alive as the app does.
        withExtendedLifetime(viewModel) { viewModel.progress.startCourse() }
        #expect(actions.log == ["course path-01"])
    }

    @Test func courseSuggestionOpensTheCourseShownAfterTheIntroduction() async {
        let next = Course(id: "path-02", kind: .path, order: 2, title: "Types and Styles", about: "", lessons: [])
        let actions = Actions()
        let model = await make(learning: LearningStub(earned: [Certificate(courseID: "path-01", date: .now)]),
                               actions: actions, courses: CoursesStub(catalog: [next]))
        #expect(model.progress.uiModel.suggestionTitle == next.title)
        #expect(model.progress.uiModel.suggestionStatusMessage == nil)
        model.progress.startCourse()
        #expect(actions.log == ["course path-02"])
    }

    @Test func YOU_R24_noCertificates_theRowOpensNothing() async {
        let settings = await make().settings.uiModel
        #expect(settings.certificates == "0")
        #expect(!settings.canOpenCertificates)
    }

    @Test func YOU_R24_aCertificate_theRowOpensTheList() async {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let viewModel = await make(learning: LearningStub(earned: [Certificate(courseID: "grape-tannat", date: day)]))
        #expect(viewModel.settings.uiModel.certificates == "1")
        #expect(viewModel.settings.uiModel.canOpenCertificates)
    }

    // MARK: FRI-R15b · Tables

    @Test func FRI_R15b_noTableSaved_theRowOpensNothing() async {
        let settings = await make().settings.uiModel
        #expect(settings.tables == "0")
        #expect(!settings.canOpenTables)
    }

    @Test func FRI_R15b_tablesSaved_theRowCountsThem_andEachOpensOverFriends() async {
        let course = SavedTable.Course(wineID: "white", courseText: "Starter", wineName: "Alvarinho",
                                       producer: "Soalheiro", why: "", grapes: [], region: "", dish: "Grilled sardines",
                                       dishWhy: "", servesText: "", ingredients: [], steps: [])
        let saved = [SavedTable(id: "t1", friendIDs: ["marina"], guests: "You & Marina", friendNames: ["Marina"],
                                footer: "", courses: [course])]
        let actions = Actions()
        let viewModel = await make(actions: actions, saved: saved)
        #expect(viewModel.settings.uiModel.tables == "1")
        #expect(viewModel.settings.uiModel.canOpenTables)
        let row = viewModel.settings.tables.uiModel.rows.first
        #expect(row?.card.guests == "You & Marina")
        #expect(row?.card.courses.map(\.wineText) == ["Alvarinho"])
        viewModel.settings.tables.open("t1")
        #expect(actions.log == ["table t1"])
    }

    @Test func YOU_R25_aCertificate_opensItsShare() async {
        let actions = Actions()
        await make(actions: actions).settings.certificates.open("grape-tannat")
        #expect(actions.log == ["certificate grape-tannat"])
    }

    @Test func YOU_R04_R07_newUser_zeros_andThePathsFirstModule() async {
        let progress = await make().progress.uiModel
        #expect(progress.stats.map(\.value) == Array(repeating: "0", count: 6))
        #expect(progress.stats.map(\.label) == ["Grapes", "Regions", "Modules", "XP", "Days", "Ongoing"])
        #expect(progress.suggestionTitle == "What Wine Is")
        #expect(progress.suggestionNote == "5 lessons · 15 min")
        #expect(progress.cta == "Start the course")
    }

    @Test func progress_groupsCompletedCourses_andPersonalizesFromTheirMetadata() {
        let path = Course(id: "path-01", kind: .path, order: 1, title: "What Wine Is", about: "An introduction to wine.", level: "Essentials", lessons: [])
        let grape = Course(id: "grape-tannat", kind: .grape, order: 1, title: "Tannat", about: "", countries: ["Uruguay"], lessons: [])
        let region = Course(id: "region-uy-canelones", kind: .region, order: 1, title: "Canelones", about: "Vineyards near Montevideo.", countries: ["Uruguay"], grapes: ["Tannat"], lessons: [])
        var content = YouContentModel()
        content.certificates = [path, grape, region, grape].map { Certificate(courseID: $0.id, date: .now) }
        content.certificateCourses = [path.id: path, grape.id: grape, region.id: region]
        let model = ProgressPresentationBuilder().build(from: content)
        #expect(model.stats.prefix(3).map(\.value) == ["1", "1", "3"])
        #expect(model.stats[0].items.first?.title == "Tannat")
        #expect(model.stats[1].items.first?.detail == "Vineyards near Montevideo.")
        #expect(Set(model.stats[2].items.map(\.id)) == Set([path.id, grape.id, region.id]))
        #expect(model.stats[2].items.first { $0.id == path.id }?.detail == "An introduction to wine.")
        #expect(model.specialist.contains("Tannat"))
        #expect(model.specialist.contains("Canelones"))
    }

    // MARK: Progress · XP

    @Test func progress_xp_listsEachLessonNewestFirst_withARunningTotal() {
        let lessons = (1...2).map {
            LessonSummary(id: "grape-tannat-l0\($0)", courseID: "grape-tannat", order: $0, title: "Lesson \($0)", subtitle: "",
                          xp: 15, minutes: 3, isReview: false, objectives: [])
        }
        let grape = Course(id: "grape-tannat", kind: .grape, order: 1, title: "Tannat", about: "", lessons: lessons)
        let first = Date(timeIntervalSince1970: 1_800_000_000)
        var content = YouContentModel()
        content.lessons = [
            "grape-tannat-l02": LessonProgress(lessonID: "grape-tannat-l02", courseID: "grape-tannat",
                                               completedAt: first.addingTimeInterval(86_400), lastOpenedAt: first, xp: 15),
            "grape-tannat-l01": LessonProgress(lessonID: "grape-tannat-l01", courseID: "grape-tannat",
                                               completedAt: first, lastOpenedAt: first, xp: 15),
            // Started, not finished: no XP yet.
            "path-01-l01": LessonProgress(lessonID: "path-01-l01", courseID: "path-01", lastOpenedAt: first)
        ]
        content.startedCourses = [grape.id: grape]
        let xp = ProgressPresentationBuilder().build(from: content).stats[3]
        #expect(xp.value == "30")
        #expect(xp.opens)
        #expect(xp.timeline.map(\.lesson) == ["Lesson 2", "Lesson 1"])
        #expect(xp.timeline.map(\.total) == [30, 15])
        #expect(xp.timeline.first?.course == "Tannat")
        #expect(xp.timeline.first?.xp == 15)
    }

    // MARK: Progress · Ongoing

    @Test func progress_ongoing_listsModulesBegunAndNotFinished_newestFirst() {
        func lessons(_ courseID: String, _ count: Int) -> [LessonSummary] {
            (1...count).map { LessonSummary(id: "\(courseID)-l0\($0)", courseID: courseID, order: $0, title: "L\($0)",
                                            subtitle: "", xp: 15, minutes: 3, isReview: false, objectives: []) }
        }
        let bordeaux = Course(id: "region-fr-bordeaux", kind: .region, order: 1, title: "Bordeaux", about: "",
                              lessons: lessons("region-fr-bordeaux", 5))
        let tannat = Course(id: "grape-tannat", kind: .grape, order: 1, title: "Tannat", about: "",
                            lessons: lessons("grape-tannat", 3))
        let path = Course(id: "path-01", kind: .path, order: 1, title: "What Wine Is", about: "",
                          lessons: lessons("path-01", 5))
        let old = Date(timeIntervalSince1970: 1_800_000_000)
        var content = YouContentModel()
        content.lessons = [
            "region-fr-bordeaux-l01": LessonProgress(lessonID: "region-fr-bordeaux-l01", courseID: bordeaux.id,
                                                     completedAt: old, lastOpenedAt: old, xp: 15),
            "path-01-l01": LessonProgress(lessonID: "path-01-l01", courseID: path.id, currentStep: 2,
                                          lastOpenedAt: old.addingTimeInterval(86_400))
        ]
        content.startedCourses = [bordeaux.id: bordeaux, tannat.id: tannat, path.id: path]
        content.startedModuleIDs = [bordeaux.id, tannat.id, path.id]
        // Tannat is finished: it is not ongoing.
        content.completedModuleIDs = [tannat.id]
        let ongoing = ProgressPresentationBuilder().build(from: content).stats[5]
        #expect(ongoing.label == "Ongoing")
        #expect(ongoing.value == "2")
        #expect(ongoing.opens)
        #expect(ongoing.items.allSatisfy { $0.courseID == $0.id })
        #expect(ongoing.items.map(\.id) == [path.id, bordeaux.id])
        #expect(ongoing.items.last?.detail == "1 of 5 lessons")
        #expect(ongoing.items.first?.group == "The Path")
    }

    // MARK: Progress · Your level (D5)

    private func pathModule(_ number: Int, _ level: String) -> Course {
        Course(id: "path-\(number)", kind: .path, order: number, title: "Module \(number)", about: "", level: level, lessons: [])
    }

    @Test func progress_level_isTheFirstLevelWithAModuleLeft() throws {
        let path = [pathModule(1, "Essentials"), pathModule(2, "Essentials"),
                    pathModule(3, "Intermediate"), pathModule(4, "Intermediate"), pathModule(5, "Intermediate"),
                    pathModule(6, "Advanced")]
        let level = try #require(LevelReading().build(path: path, completed: ["path-1", "path-2", "path-4"]))
        #expect(level.name == "Intermediate")
        #expect(level.levels == ["Essential", "Intermediate", "Advanced"])
        #expect(level.index == 1)
        #expect(level.line == "1 of 3 modules · Next: Advanced")
        #expect(level.sheet.note == level.line)
        #expect(level.sheet.groups.map(\.title) == ["To do", "Done"])
        #expect(level.sheet.groups.first?.items.map(\.courseID) == ["path-3", "path-5"])
        #expect(level.sheet.groups.last?.items.first?.courseID == nil)
    }

    @Test func progress_level_everyModuleDone_finishesThePath() throws {
        let path = [pathModule(1, "Essentials"), pathModule(2, "Expert")]
        let level = try #require(LevelReading().build(path: path, completed: ["path-1", "path-2"]))
        #expect(level.name == "Expert")
        #expect(level.index == level.levels.count)
        #expect(level.line == "You finished The Path.")
    }

    @Test func progress_level_barGrowsWithEachLessonOfTheLevel() throws {
        func module(_ number: Int, _ level: String, lessons: Int) -> Course {
            var course = pathModule(number, level)
            course.lessons = (1...lessons).map {
                LessonSummary(id: "path-\(number)-l\($0)", courseID: course.id, order: $0, title: "", subtitle: "", xp: 15,
                              minutes: 5, isReview: false, objectives: [])
            }
            return course
        }
        // Intermediate: module 2 finished (4 lessons) and one lesson of module 3 (of 4): 5 of 8.
        let path = [module(1, "Essentials", lessons: 2), module(2, "Intermediate", lessons: 4),
                    module(3, "Intermediate", lessons: 4), module(4, "Advanced", lessons: 2)]
        let level = try #require(LevelReading().build(path: path, completed: ["path-1", "path-2"],
                                                      lessonsDone: ["path-3-l1", "path-4-l1"]))
        #expect(level.index == 1)
        #expect(level.fraction == 5.0 / 8.0)
        #expect(level.lessonsLine == "5 of 8 lessons in this level")
    }

    // MARK: Progress · Weekly goal

    @Test func progress_weekGoal_countsTheDaysStudiedThisWeek() throws {
        // Sunday 6 December is today and the first day of the week: one lesson today, one yesterday (last week).
        var builder = ProgressPresentationBuilder(studyDays: StudyDaysBuilder(now: studyNow, calendar: studyCalendar))
        builder.weeklyGoal = 2
        var content = YouContentModel()
        content.lessons = ["a": finished("a", daysAgo: 0), "b": finished("b", daysAgo: 1)]
        let week = try #require(builder.build(from: content).weekGoal)
        #expect(week.goal == 2)
        #expect(week.days.map(\.studied) == [true] + Array(repeating: false, count: 6))
        #expect(week.days.map(\.isToday) == [true] + Array(repeating: false, count: 6))
        #expect(week.days.filter { $0.isFuture }.count == 6)
        #expect(week.value == "1")
        #expect(week.caption == "of 2 days")
        #expect(week.goalLabel == "2 days a week")
        #expect(week.canDecrease && week.canIncrease)
        builder.weeklyGoal = 1
        let single = try #require(builder.build(from: content).weekGoal)
        #expect(single.caption == "of 1 day")
        #expect(!single.canDecrease)
    }

    @Test func progress_weekGoal_tilesCarryTheDayAndTheDaysWine() throws {
        // The week of Sunday 6 December: a lesson today and on Tuesday 8; a wine photographed today, another on a day
        // without a lesson.
        let builder = ProgressPresentationBuilder(studyDays: StudyDaysBuilder(now: studyNow.addingTimeInterval(2 * 86_400),
                                                                              calendar: studyCalendar))
        var content = YouContentModel()
        content.lessons = ["a": finished("a", daysAgo: 0), "b": finished("b", daysAgo: -2)]
        let label = Data([1, 2, 3])
        content.tasted = [
            CellarEntry(id: "w1", name: "One", status: .tasted, photoFront: label, createdAt: studyNow),
            CellarEntry(id: "w2", name: "Two", status: .tasted, photoFront: Data([9]),
                        createdAt: studyNow.addingTimeInterval(86_400))
        ]
        let week = try #require(builder.build(from: content).weekGoal)
        #expect(week.days.map(\.number) == ["6", "7", "8", "9", "10", "11", "12"])
        #expect(week.days.allSatisfy { !$0.name.isEmpty })
        #expect(week.days[0].photo == label)
        // Monday had a wine but no lesson: its tile stays empty.
        #expect(week.days[1].photo == nil)
        #expect(week.days[2].studied && week.days[2].photo == nil)
        #expect(week.days.allSatisfy { (1...UVVAIllustration.grapeCount).contains($0.grape) })
    }

    @Test func progress_weekGoal_showsTheMonthWithThisWeekWhole() throws {
        // Tuesday 1 December: this week began on Sunday 29 November, so those two days show before day 1.
        let builder = ProgressPresentationBuilder(studyDays: StudyDaysBuilder(now: studyNow.addingTimeInterval(-5 * 86_400),
                                                                              calendar: studyCalendar))
        var content = YouContentModel()
        content.lessons = ["a": finished("a", daysAgo: 7)]
        let week = try #require(builder.build(from: content).weekGoal)
        #expect(week.monthTitle == "december")
        #expect(week.weekdays.count == 7)
        #expect(week.cells.count == 35)
        #expect(week.cells[0]?.number == "29" && week.cells[0]?.otherMonth == true && week.cells[0]?.studied == true)
        #expect(week.cells[2]?.number == "1" && week.cells[2]?.isToday == true)
        #expect(week.cells.compactMap { $0 }.filter(\.inThisWeek).count == 7)
        #expect(week.cells.suffix(4).allSatisfy { $0 == nil })
    }

    @Test func progress_weekGoal_isReachedOnceTheDaysAreStudied() throws {
        // Tuesday 8 December, goal of 2 days.
        var builder = ProgressPresentationBuilder(studyDays: StudyDaysBuilder(now: studyNow.addingTimeInterval(2 * 86_400),
                                                                              calendar: studyCalendar))
        builder.weeklyGoal = 2
        var content = YouContentModel()
        content.lessons = ["a": finished("a", daysAgo: 0)]
        #expect(try #require(builder.build(from: content).weekGoal).reached == false)
        content.lessons["b"] = finished("b", daysAgo: -2)
        #expect(try #require(builder.build(from: content).weekGoal).reached)
    }

    // MARK: Progress · Study days

    /// Sunday 6 December 2026, noon UTC, in a calendar whose weeks start on Sunday.
    private let studyNow = Date(timeIntervalSince1970: 1_796_558_400)
    private var studyCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 1
        return calendar
    }

    private func finished(_ id: String, daysAgo: Int, hour: Int = 0) -> LessonProgress {
        let date = studyNow.addingTimeInterval(Double(-daysAgo * 86_400 + hour * 3_600))
        return LessonProgress(lessonID: id, courseID: "c", completedAt: date, lastOpenedAt: date, xp: 15)
    }

    @Test func progress_studyDays_countsDaysNotLessons_andBothStreaks() {
        let builder = StudyDaysBuilder(now: studyNow, calendar: studyCalendar)
        // Two lessons yesterday count once; the run of three ended last month gives the longest streak.
        let days = builder.build(from: [finished("a", daysAgo: 1), finished("b", daysAgo: 1, hour: 3),
                                        finished("c", daysAgo: 2),
                                        finished("d", daysAgo: 40), finished("e", daysAgo: 41), finished("f", daysAgo: 42),
                                        LessonProgress(lessonID: "g", courseID: "c", lastOpenedAt: studyNow)])
        #expect(days.count == 5)
        #expect(days.currentStreak == 2)
        #expect(days.longestStreak == 3)
        #expect(days.weekdays.count == 7)
        #expect(days.months.count == 3)
        let december = days.months[0]
        #expect(december.dayCount == 31)
        // 1 December 2026 is a Tuesday: two blanks under Sunday and Monday.
        #expect(december.leadingBlanks == 2)
        #expect(december.studied == [4, 5])
        #expect(december.today == 6)
        #expect(days.months[2].today == nil)
    }

    @Test func progress_studyDays_aMissedDayEndsTheCurrentStreak() {
        let builder = StudyDaysBuilder(now: studyNow, calendar: studyCalendar)
        let days = builder.build(from: [finished("a", daysAgo: 2), finished("b", daysAgo: 3)])
        #expect(days.currentStreak == 0)
        #expect(days.longestStreak == 2)
    }

    @Test func progress_studyDays_withoutLessons_opensNoSheet() {
        let stat = ProgressPresentationBuilder().build(from: YouContentModel()).stats[4]
        #expect(stat.label == "Days")
        #expect(stat.value == "0")
        #expect(!stat.opens)
    }

    private func region(_ id: String, _ title: String, country: String = "France", grapes: [String] = []) -> Course {
        Course(id: id, kind: .region, order: 1, title: title, about: "", countries: [country], grapes: grapes, lessons: [])
    }

    private func grape(_ id: String, _ title: String, color: String = "red", countries: [String] = ["France"], aliases: [String] = []) -> Course {
        Course(id: id, kind: .grape, order: 1, title: title, about: "", color: color, countries: countries, aliases: aliases, lessons: [])
    }

    @Test func specialist_groupsRegionsByTheGrapeThatLeadsThem_underItsOtherNames() {
        let tempranillo = grape("grape-tempranillo", "Tempranillo", countries: ["Spain"], aliases: ["Tinta Roriz"])
        let rioja = region("region-es-rioja", "Rioja", country: "Spain", grapes: ["Tempranillo", "Garnacha"])
        let douro = region("region-pt-douro", "Douro", country: "Portugal", grapes: ["Tinta Roriz"])
        let reading = SpecialistReading()
        let story = reading.text(completed: [tempranillo, rioja, douro], catalog: [])
        #expect(story == "You’re a specialist in Tempranillo wines: Douro and Rioja.")
        #expect(story == reading.text(completed: [douro, tempranillo, rioja], catalog: []))
    }

    @Test func specialist_namesTheFrenchClassics() {
        let regions = [region("region-fr-bordeaux", "Bordeaux"), region("region-fr-burgundy", "Burgundy"),
                       region("region-fr-champagne", "Champagne")]
        #expect(SpecialistReading().text(completed: regions, catalog: [])
            == "You’re a specialist in French classics: Bordeaux, Burgundy, and Champagne.")
    }

    @Test func specialist_prefersOneKindOfWineFromOnePlace_overABroaderGroup() {
        let regions = [region("region-es-rioja", "Rioja", country: "Spain", grapes: ["Tempranillo"]),
                       region("region-es-ribera-del-duero", "Ribera del Duero", country: "Spain", grapes: ["Tinto Fino"]),
                       region("region-pt-douro", "Douro", country: "Portugal", grapes: ["Touriga Nacional"]),
                       region("region-fr-bordeaux", "Bordeaux", grapes: ["Cabernet Sauvignon"])]
        #expect(SpecialistReading().text(completed: regions, catalog: [])
            == "You’re a specialist in reds from the Iberian Peninsula: Douro, Ribera del Duero, and Rioja.")
    }

    @Test func specialist_groupsFortifiedWinesAcrossBorders() {
        let regions = [region("region-pt-douro", "Douro", country: "Portugal"), region("region-es-jerez", "Jerez", country: "Spain"),
                       region("region-pt-madeira", "Madeira", country: "Portugal")]
        #expect(SpecialistReading().text(completed: regions, catalog: [])
            == "You’re a specialist in fortified wines from the Iberian Peninsula: Douro, Jerez, and Madeira.")
    }

    @Test func specialist_groupsGrapesByTheWineTheyMake() {
        let grapes = [grape("grape-malbec", "Malbec", countries: ["Argentina", "France"]),
                      grape("grape-tannat", "Tannat", countries: ["Uruguay", "France"]),
                      grape("grape-syrah", "Syrah", countries: ["France", "Australia"])]
        #expect(SpecialistReading().text(completed: grapes, catalog: [])
            == "You’re a specialist in red-wine grapes: Malbec, Syrah, and Tannat.")
    }

    @Test func specialist_oneCourse_saysWhereTheLearnerStarted() {
        let mendoza = region("region-ar-mendoza", "Mendoza", country: "Argentina", grapes: ["Malbec"])
        #expect(SpecialistReading().text(completed: [mendoza], catalog: []) == "You’ve started with reds from Argentina: Mendoza.")
    }

    // MARK: YOU-R09, R10, R13 · Map

    @Test func YOU_R10_onlyTheQuiz_hidesOverTime() async throws {
        let map = try #require(await make().map.uiModel.content)
        #expect(map.snapshots.isEmpty)
    }

    @Test func YOU_R10_afterARating_showsTheNewMapAndOnlyChangedAxes() async throws {
        let rated = MapChange(date: .now, cause: .rating(wineKey: "w", verdict: .yes),
                              values: [.acidity: 7, .fruit: 7, .body: 5, .sweetness: 0.5])
        let map = try #require(await make(history: [quiz, rated]).map.uiModel.content)
        #expect(map.snapshots.count == 2)
        #expect(map.snapshots.first?.isInitial == true)
        let selected = try #require(map.snapshots.last)
        #expect(!selected.isInitial)
        #expect(selected.map[.fruit] == 7)
        // Deltas are in position, as the map is shown: dry (1.0) reads 1.5, bone dry (0.5) reads 0.
        #expect(selected.deltas.first { $0.axis == .fruit }?.value == position(7) - position(6))
        #expect(selected.deltas.first { $0.axis == .sweetness }?.value == -1.5)
        #expect(selected.deltas.count == 2)
        #expect(map.lastChange == "Your last wine raised your fruit.")
    }

    @Test func YOU_R10_aRatingOnTheDayTheMapWasMade_showsTheFirstMapAndTheNewOne() async throws {
        let rated = MapChange(date: quiz.date.addingTimeInterval(60), cause: .rating(wineKey: "w", verdict: .yes),
                              values: [.acidity: 7, .fruit: 7, .body: 5, .sweetness: 1])
        let map = try #require(await make(history: [quiz, rated]).map.uiModel.content)
        #expect(map.snapshots.map(\.date) == [quiz.date, rated.date])
        #expect(map.snapshots.map(\.isInitial) == [true, false])
        #expect(map.snapshots.map { $0.map[.fruit] } == [6, 7])
        #expect(map.snapshots.first?.deltas.isEmpty == true)
        #expect(map.historyDeltas == [MapDeltaRow(axis: .fruit, value: position(7) - position(6))])
    }

    @Test func YOU_R10_keepsTheFirstMapAndFiveDistinctMeasurementsFromTheSameDay() async throws {
        let ratings = (1...8).map { index in
            MapChange(date: quiz.date.addingTimeInterval(Double(index)), cause: .rating(wineKey: "w", verdict: .yes),
                      values: [.acidity: 7, .fruit: index == 8 ? 8 : (index.isMultiple(of: 2) ? 6 : 8),
                               .body: 5, .sweetness: 1])
        }
        let viewModel = await make(history: [quiz] + ratings)
        let latest = try #require(viewModel.map.uiModel.content)
        // The eighth rating left the map where it was: the line holds the first map and the five latest that moved it.
        #expect(latest.snapshots.map(\.date) == [quiz.date] + ratings[2..<7].map(\.date))
        #expect(latest.lastChange == "Your last wine raised your fruit.")

        #expect(latest.snapshots.map { $0.map[.fruit] } == [6, 8, 6, 8, 6, 8])
        let oldest = try #require(latest.snapshots.dropFirst().first)
        #expect(oldest.map[.fruit] == 8)
        #expect(oldest.deltas == [MapDeltaRow(axis: .fruit, value: position(8) - position(6))])
    }

    @Test func YOU_R10_animatesCoordinatesAndFinishesAtTheSelectedMeasurement() {
        let start = Date(timeIntervalSince1970: 1_000)
        let from = [0.4, 0.6]
        let target = [0.405, 0.58]
        let transition = HistoryMapTransition(from: from, to: target, startedAt: start)
        let halfway = transition.values(at: start.addingTimeInterval(HistoryMapTransition.duration / 2))
        #expect(transition.values(at: start) == from)
        #expect(halfway[0] > from[0] && halfway[0] < target[0])
        #expect(halfway[1] < from[1] && halfway[1] > target[1])
        #expect(transition.values(at: start.addingTimeInterval(1)) == target)
    }

    @Test func YOU_R10_keepsSmallChangesAtTheirExactSavedValues() async throws {
        let rated = MapChange(date: quiz.date, cause: .rating(wineKey: "w", verdict: .yes),
                              values: [.acidity: 7, .fruit: 6.01, .body: 5, .sweetness: 1])
        let map = try #require(await make(history: [quiz, rated]).map.uiModel.content)
        #expect(map.snapshots.count == 2)
        #expect(map.snapshots.last?.map[.fruit] == 6.01)
    }

    @Test func YOU_R10_historyChart_endsOnTheCurrentMapAsDrawnAtTheTop() async throws {
        let ratings = [6.0, 6.135].enumerated().map { index, fruit in
            MapChange(date: quiz.date.addingTimeInterval(Double(index)), cause: .rating(wineKey: "w", verdict: .yes),
                      values: [.acidity: 7, .fruit: fruit, .body: 5, .sweetness: 1.2])
        }
        let model = try #require(await make(history: [quiz] + ratings).map.uiModel.content)
        #expect(model.historyChartValues.last == model.map.chartValues)
    }

    @Test func YOU_R10_historyChart_magnifiesEveryAxisByOneFactor() async throws {
        let ratings = [6.0, 6.135].enumerated().map { index, fruit in
            MapChange(date: quiz.date.addingTimeInterval(Double(index)), cause: .rating(wineKey: "w", verdict: .yes),
                      values: [.acidity: 7, .fruit: fruit, .body: 5, .sweetness: 1.2])
        }
        let model = try #require(await make(history: [quiz] + ratings).map.uiModel.content)
        let real = model.snapshots.map(\.map.chartValues)
        let drawn = model.historyChartValues
        let latest = try #require(real.last)
        let fruit = try #require(PalateAxis.allCases.firstIndex(of: .fruit))
        let sweetness = try #require(PalateAxis.allCases.firstIndex(of: .sweetness))
        // The first map moved on fruit and sweetness: both are drawn away from today by the same factor.
        let fruitZoom = (drawn[0][fruit] - latest[fruit]) / (real[0][fruit] - latest[fruit])
        let sweetnessZoom = (drawn[0][sweetness] - latest[sweetness]) / (real[0][sweetness] - latest[sweetness])
        #expect(fruitZoom > 1)
        #expect(abs(fruitZoom - sweetnessZoom) < 0.000001)
    }

    @Test func YOU_R10_historyChart_keepsLargeMovementsOnTheRadar() async throws {
        let ratings = [4.0, 7.0, 9.0].map { fruit in
            MapChange(date: quiz.date, cause: .rating(wineKey: "w", verdict: .yes), values: [.fruit: fruit])
        }
        let model = try #require(await make(history: [quiz] + ratings).map.uiModel.content)
        let fruit = try #require(PalateAxis.allCases.firstIndex(of: .fruit))
        let coordinates = model.historyChartValues.map { $0[fruit] }
        #expect(coordinates.allSatisfy { $0 >= -0.000001 && $0 <= 1.000001 })
        #expect(coordinates[1] < coordinates[0] && coordinates[0] < coordinates[2] && coordinates[2] < coordinates[3])
    }

    @Test func YOU_R10_showsTheNetChangeFromTheFirstMapToTheLast() async throws {
        let ratings = (1...7).map { index in
            MapChange(date: quiz.date.addingTimeInterval(Double(index)), cause: .rating(wineKey: "w", verdict: .yes),
                      values: [.acidity: index.isMultiple(of: 2) ? 8 : 7,
                               .fruit: index == 1 ? 8 : 7 + Double(index) * 0.04,
                               .body: 5, .sweetness: 1])
        }
        let model = try #require(await make(history: [quiz] + ratings).map.uiModel.content)
        let fruit = try #require(model.historyDeltas.first { $0.axis == .fruit })
        #expect(abs(fruit.value - (position(7.28) - position(6))) < 0.000001)
        #expect(model.historyDeltas.map(\.axis) == [.fruit])
    }

    @Test func YOU_R10_aRedoneQuizWithoutRatings_hidesOverTime() async throws {
        let rated = MapChange(date: quiz.date.addingTimeInterval(1), cause: .rating(wineKey: "w", verdict: .yes),
                              values: [.acidity: 7, .fruit: 7])
        let redo = MapChange(date: quiz.date.addingTimeInterval(2), cause: .quiz, values: [.acidity: 3, .fruit: 8])
        let map = try #require(await make(history: [quiz, rated, redo]).map.uiModel.content)
        #expect(map.snapshots.isEmpty)
    }

    @Test func YOU_R13_redo_opensTheQuiz() async {
        let actions = Actions()
        let viewModel = await make(actions: actions)
        viewModel.map.redoMap()
        #expect(actions.log == ["redo"])
    }

    @Test func YOU_R12_shareLink_usesTheIDNotTheName() async {
        let message = await make().map.uiModel.shareMessage
        #expect(message.contains("uvva.app/invite/u1"))
    }

    // MARK: YOU-R14, R15 · Conta

    @Test func YOU_R14_settings_rows() async {
        let settings = await make().settings.uiModel
        #expect(settings.name == "Elisa")
        #expect(settings.signedInWith == "Apple")
        #expect(settings.phone == "+351 912 345 678")
        #expect(settings.reminder == "Set a time")
    }

    /// One UVVA account per iCloud: a Google login connected to an Apple account shows both, each once.
    @Test func YOU_R14_settings_connectedLogins_listEachProviderOnce() {
        var profile = elisa
        profile.linkedLogins = [AuthLogin(provider: .google, userID: "g1"), AuthLogin(provider: .apple, userID: "a2")]
        #expect(SettingsPresentationBuilder.providerNames(of: profile)
            == ["Apple", "Google"].formatted(.list(type: .and)))
        #expect(SettingsPresentationBuilder.providerNames(of: elisa) == "Apple")
    }

    @Test func YOU_R15_oneLetterName_isRefused() async {
        let profiles = ProfilesSpy(elisa)
        let viewModel = await make(profiles: profiles)
        #expect(await viewModel.settings.editName.saveName(" E ") == false)
        #expect(await viewModel.settings.editName.saveName(" Lisa ") == true)
        #expect(profiles.profile?.firstName == "Lisa")
    }

    @Test func YOU_R15_newPhone_swapsTheContactKey() async throws {
        let social = SocialSpy()
        let profiles = ProfilesSpy(elisa)
        let viewModel = await make(profiles: profiles, social: social)
        #expect(await viewModel.settings.editPhone.savePhone(national: "912000000", country: PhoneCountries.country(region: "PT")!))
        try await Task.sleep(for: .milliseconds(50))
        #expect(profiles.profile?.phone == "+351912000000")
        #expect(social.calls.contains("key-+351912345678"))
        #expect(social.calls.contains("key++351912000000"))
    }

    @Test func YOU_R15_emptyPhone_removesTheNumberAndItsKey() async throws {
        let social = SocialSpy()
        let profiles = ProfilesSpy(elisa)
        let viewModel = await make(profiles: profiles, social: social)
        #expect(await viewModel.settings.editPhone.savePhone(national: "", country: PhoneCountries.country(region: "PT")!))
        try await Task.sleep(for: .milliseconds(50))
        #expect(profiles.profile?.phone == nil)
        #expect(social.calls == ["key-+351912345678"])
    }

    // MARK: YOU-R14a · Foto de perfil

    /// A picture as it comes from the library: any size, any format.
    private func picture(width: CGFloat = 40, height: CGFloat = 20) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    @Test func YOU_R14a_chosenPhoto_isADraftUntilSave() async throws {
        let profiles = ProfilesSpy(elisa)
        let viewModel = await make(profiles: profiles)
        let editor = viewModel.settings.editPhoto
        let original = picture()
        editor.prepare()
        #expect(!editor.uiModel.hasPhoto && !editor.uiModel.canSave)

        await editor.pickPhoto { original }
        let draft = try #require(editor.uiModel.photo)
        #expect(UIImage(data: draft)?.size == CGSize(width: 512, height: 512))
        #expect(editor.uiModel.canSave)
        #expect(profiles.profile?.photo == nil)
        #expect(viewModel.uiModel.header.photo == nil)

        #expect(await editor.savePhoto(draft))
        #expect(profiles.profile?.photo == draft)
        #expect(viewModel.uiModel.header.photo == draft)
        #expect(viewModel.settings.uiModel.photo == draft)
    }

    // MARK: YOU-R14b · Handle

    @Test func YOU_R14b_settings_showTheHandle_orAskToChooseOne() async {
        var withHandle = elisa
        withHandle.handle = "elisa"
        #expect(await make(profiles: ProfilesSpy(withHandle)).settings.uiModel.handle == "@elisa")
        #expect(await make().settings.uiModel.handle == "Choose")
    }

    @Test func YOU_R14b_newHandle_isReservedKept_andPublished() async throws {
        var withHandle = elisa
        withHandle.handle = "elisa"
        let profiles = ProfilesSpy(withHandle)
        let social = SocialSpy()
        _ = social.handles.claim("elisa", userID: "u1")
        let viewModel = await make(profiles: profiles, social: social)
        let editor = viewModel.settings.editHandle
        editor.prepare()
        #expect(!editor.uiModel.canSave)
        editor.updateHandle("@Elisa.Wine")
        #expect(editor.uiModel.handle == "elisa.wine")
        #expect(await editor.saveHandle())
        #expect(profiles.profile?.handle == "elisa.wine")
        #expect(social.handles.holder(of: "elisa.wine") == "u1")
        #expect(social.handles.holder(of: "elisa") == nil)
        #expect(viewModel.settings.uiModel.handle == "@elisa.wine")
        try await Task.sleep(for: .milliseconds(50))
        #expect(social.lastPublished?.handle == "elisa.wine")
    }

    @Test func YOU_R14b_handleTaken_saysSo_andKeepsTheOld() async {
        var withHandle = elisa
        withHandle.handle = "elisa"
        let profiles = ProfilesSpy(withHandle)
        let social = SocialSpy()
        _ = social.handles.claim("marina", userID: "someone-else")
        let viewModel = await make(profiles: profiles, social: social)
        let editor = viewModel.settings.editHandle
        editor.prepare()
        editor.updateHandle("marina")
        #expect(await editor.saveHandle() == false)
        #expect(editor.uiModel.notice == editor.uiModel.takenText)
        #expect(profiles.profile?.handle == "elisa")
    }

    @Test func YOU_R14b_invalidHandle_cannotBeSaved() async {
        let editor = await make().settings.editHandle
        editor.updateHandle("el")
        #expect(!editor.uiModel.canSave)
        #expect(editor.uiModel.validationMessage == "From 3 to 20 characters")
        editor.updateHandle("uvva")
        #expect(editor.uiModel.validationMessage == "That one is reserved")
    }

    /// A name saved from a copy of the profile read before the handle was reserved keeps the handle published.
    @Test func YOU_R14b_editingTheName_keepsTheHandlePublished() async throws {
        let profiles = ProfilesSpy(elisa)
        let social = SocialSpy()
        let viewModel = await make(profiles: profiles, social: social)
        try await profiles.saveHandle("elisa")
        #expect(await viewModel.settings.editName.saveName("Lisa"))
        try await Task.sleep(for: .milliseconds(50))
        #expect(social.lastPublished?.handle == "elisa")
        #expect(viewModel.settings.uiModel.handle == "@elisa")
    }

    /// Friends see the photo with the name: saving it publishes the profile, the map still in it.
    @Test func YOU_R14_savedPhoto_goesToThePublicProfile() async throws {
        let social = SocialSpy()
        let viewModel = await make(social: social)
        let editor = viewModel.settings.editPhoto
        let photo = try #require(UIImage(systemName: "star")?.pngData())
        #expect(await editor.savePhoto(photo))
        try await Task.sleep(for: .milliseconds(50))
        #expect(social.lastPublished?.photo == photo)
        #expect(social.lastPublished?.map != nil)

        #expect(await editor.savePhoto(nil))
        try await Task.sleep(for: .milliseconds(50))
        #expect(social.lastPublished?.photo == nil)
    }

    /// The average colour of a picture, as 0...1 channels.
    private func averageColor(_ data: Data) -> (red: Double, green: Double, blue: Double)? {
        guard let cgImage = UIImage(data: data)?.cgImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Double(pixel[0]) / 255, Double(pixel[1]) / 255, Double(pixel[2]) / 255)
    }

    @Test func YOU_R14a_chosenPhoto_isWashedInTheBluesOfTheSky() async throws {
        let editor = await make().settings.editPhoto
        let original = picture()
        editor.prepare()
        await editor.pickPhoto { original }
        let washed = try #require(editor.uiModel.photo)
        let color = try #require(averageColor(washed))
        #expect(color.blue > color.red)
        #expect(color.green > color.red)
    }

    @Test func YOU_R14a_deeperLayers_takeADeeperBlue() {
        let haze = PhotoWash.tone(depth: 0), sky = PhotoWash.tone(depth: 1)
        #expect(sky.light.blue < haze.light.blue && sky.shadow.blue < haze.shadow.blue)
        #expect(sky.light.blue > sky.light.red && sky.shadow.blue > sky.shadow.red)
        #expect(PhotoWash.depths(objects: 0) == [0.15])
        let layers = PhotoWash.depths(objects: 3)
        #expect(layers.count == 4)
        #expect(layers.dropFirst().allSatisfy { $0 > layers[0] })
        #expect(Array(layers.dropFirst()) == layers.dropFirst().sorted(by: >))
    }

    @Test func YOU_R14a_eachObject_isWashedDeeperThanTheBackground() throws {
        let square = CGRect(x: 0, y: 0, width: 100, height: 100)
        let photo = CIImage(color: CIColor(red: 0.6, green: 0.6, blue: 0.6)).cropped(to: square)
        // One object on the left half, one on the top right quarter.
        let large = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 50, height: 100))
            .composited(over: CIImage(color: .black).cropped(to: square))
        let small = CIImage(color: .white).cropped(to: CGRect(x: 50, y: 50, width: 50, height: 50))
            .composited(over: CIImage(color: .black).cropped(to: square))
        let washed = PhotoWash.wash(photo, masks: [large, small])
        let context = CIContext()
        func blue(at x: CGFloat, _ y: CGFloat) throws -> Double {
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(washed, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: x, y: y, width: 1, height: 1),
                           format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            #expect(pixel[2] > pixel[0])
            return Double(pixel[2])
        }
        let largeObject = try blue(at: 25, 50), smallObject = try blue(at: 75, 75), background = try blue(at: 75, 25)
        #expect(largeObject < smallObject)
        #expect(smallObject < background)
    }

    @Test func YOU_R14a_removePhoto_goesBackToNoPhoto() async {
        var withPhoto = elisa
        withPhoto.photo = picture()
        let profiles = ProfilesSpy(withPhoto)
        let viewModel = await make(profiles: profiles)
        let editor = viewModel.settings.editPhoto
        editor.prepare()
        #expect(editor.uiModel.hasPhoto && !editor.uiModel.canSave)

        editor.removePhoto()
        #expect(!editor.uiModel.hasPhoto && editor.uiModel.canSave)
        #expect(profiles.profile?.photo != nil)

        #expect(await editor.savePhoto(editor.uiModel.photo))
        #expect(profiles.profile?.photo == nil)
        #expect(viewModel.uiModel.header.photo == nil)
    }

    @Test func YOU_R14a_photoThatCannotBeOpened_keepsTheDraft_andSaysSo() async {
        let editor = await make().settings.editPhoto
        editor.prepare()
        await editor.pickPhoto { Data([1, 2, 3]) }
        #expect(editor.uiModel.notice == editor.uiModel.thatPhotoCouldNotBeText)
        #expect(!editor.uiModel.hasPhoto && !editor.uiModel.canSave && !editor.uiModel.isLoading)

        let original = picture()
        await editor.pickPhoto { original }
        #expect(editor.uiModel.notice == nil)
        await editor.pickPhoto { nil }
        #expect(editor.uiModel.notice == editor.uiModel.thatPhotoCouldNotBeText)
        #expect(editor.uiModel.hasPhoto)
    }

    @Test func YOU_R14a_closingWithoutSave_dropsTheDraft() async {
        let profiles = ProfilesSpy(elisa)
        let editor = await make(profiles: profiles).settings.editPhoto
        let original = picture()
        editor.prepare()
        await editor.pickPhoto { original }
        editor.prepare()
        #expect(!editor.uiModel.hasPhoto && !editor.uiModel.canSave)
        #expect(profiles.profile?.photo == nil)
    }

    @Test func YOU_R14a_saveFails_staysOnTheDraft_andSaysSo() async {
        let viewModel = await make(profiles: ProfilesSpy(elisa, failsSaving: true))
        let editor = viewModel.settings.editPhoto
        let original = picture()
        editor.prepare()
        await editor.pickPhoto { original }
        #expect(await editor.savePhoto(editor.uiModel.photo) == false)
        #expect(editor.uiModel.notice == editor.uiModel.yourChangesCouldNotBeText)
        #expect(editor.uiModel.hasPhoto && editor.uiModel.canSave)
        #expect(viewModel.uiModel.header.photo == nil)
    }

    // MARK: YOU-R18 to R20 · Lembrete

    @Test func YOU_R20_firstReminder_asksPermission_andSchedules() async {
        let reminders = RemindersSpy()
        let viewModel = await make(reminders: reminders)
        _ = await viewModel.settings.reminder.saveReminder(Reminder(hour: 19, weekdays: [2, 4, 6]))
        #expect(reminders.permissionRequests == 1)
        #expect(reminders.scheduled == [Reminder(hour: 19, weekdays: [2, 4, 6])])
        #expect(viewModel.settings.uiModel.reminder == "19:00")
        _ = await viewModel.settings.reminder.saveReminder(nil)
        #expect(reminders.scheduled.last == .some(nil))
        #expect(viewModel.settings.uiModel.reminder == "Set a time")
    }

    // MARK: YOU-R22 · Mapa público

    @Test func YOU_R22_mapPublic_isTheDefault_andTurningItOffHidesTheMap() async throws {
        let social = SocialSpy()
        let viewModel = await make(social: social)
        #expect(viewModel.settings.uiModel.mapVisibility == "Public")
        await viewModel.settings.setMapPublic(false)
        try await Task.sleep(for: .milliseconds(50))
        #expect(viewModel.settings.uiModel.mapVisibility == "Friends")
        #expect(social.calls.last == "publish map:false")
    }

    // MARK: YOU-R26, R27 · Sair e apagar

    @Test func YOU_R26_signOut_cancelsTheReminder_andEndsTheSession() async {
        let reminders = RemindersSpy()
        let actions = Actions()
        let viewModel = await make(reminders: reminders, actions: actions)
        await viewModel.settings.signOut()
        #expect(reminders.scheduled == [nil])
        #expect(actions.log == ["signOut"])
    }

    @Test func YOU_R27_delete_removesPublicAndPrivateData() async {
        let social = SocialSpy()
        let profiles = ProfilesSpy(elisa)
        let actions = Actions()
        let viewModel = await make(profiles: profiles, social: social, actions: actions)
        await viewModel.settings.deleteAccount()
        #expect(social.calls == ["delete u1"])
        #expect(profiles.deleted)
        #expect(actions.log == ["deleted"])
        #expect(!viewModel.settings.uiModel.deleteFailed)
    }

    @Test func YOU_R27_offline_keepsEverything_andShowsTheFailureCard() async {
        let profiles = ProfilesSpy(elisa)
        let actions = Actions()
        let viewModel = await make(profiles: profiles, social: SocialSpy(failsDeleting: true), actions: actions)
        await viewModel.settings.deleteAccount()
        #expect(!profiles.deleted)
        #expect(actions.log.isEmpty)
        #expect(viewModel.settings.uiModel.deleteFailed)
        #expect(!viewModel.settings.uiModel.isWorking)
    }

    @Test func YOU_R27_theFailureCard_leavesOnDismiss_andStaysThroughAReload() async {
        let viewModel = await make(social: SocialSpy(failsDeleting: true))
        await viewModel.settings.deleteAccount()
        await viewModel.load()
        #expect(viewModel.settings.uiModel.deleteFailed)
        viewModel.settings.dismissDeleteFailure()
        #expect(!viewModel.settings.uiModel.deleteFailed)
    }

    @Test func savingName_updatesHeaderMapAndSettingsTogether() async {
        let viewModel = await make()
        #expect(await viewModel.settings.editName.saveName(" Lisa "))
        #expect(viewModel.uiModel.header.name == "Lisa")
        #expect(viewModel.map.uiModel.name == "Lisa")
        #expect(viewModel.settings.uiModel.name == "Lisa")
    }

    @Test func failedNameSave_keepsSharedProfileAndShowsEditorError() async {
        let profiles = ProfilesSpy(elisa, failsSaving: true)
        let viewModel = await make(profiles: profiles)
        #expect(await viewModel.settings.editName.saveName("Lisa") == false)
        #expect(viewModel.uiModel.header.name == "Elisa")
        #expect(viewModel.settings.uiModel.name == "Elisa")
        #expect(viewModel.settings.editName.uiModel.notice != nil)
        #expect(!viewModel.settings.editName.uiModel.isSaving)
    }

    @Test func failedPhoneSave_doesNotChangeThePublicContactKey() async {
        let social = SocialSpy()
        let viewModel = await make(profiles: ProfilesSpy(elisa, failsSaving: true), social: social)
        #expect(await viewModel.settings.editPhone.savePhone(national: "912000000",
                                                            country: PhoneCountries.country(region: "PT")!) == false)
        #expect(social.calls.isEmpty)
        #expect(viewModel.settings.uiModel.phone == "+351 912 345 678")
        #expect(viewModel.settings.editPhone.uiModel.notice != nil)
    }

    @Test func failedReminderSave_doesNotScheduleOrChangeSettings() async {
        let reminders = RemindersSpy(failsSaving: true)
        let viewModel = await make(reminders: reminders)
        #expect(await viewModel.settings.reminder.saveReminder(Reminder(hour: 19, weekdays: [2])) == false)
        #expect(reminders.scheduled.isEmpty)
        #expect(viewModel.settings.uiModel.reminder == "Set a time")
        #expect(viewModel.settings.reminder.uiModel.notice != nil)
        #expect(!viewModel.settings.reminder.uiModel.isSaving)
    }

    @Test func failedPublicDeletion_keepsNotificationsAndSession() async {
        let reminders = RemindersSpy()
        let profiles = ProfilesSpy(elisa)
        let actions = Actions()
        let viewModel = await make(profiles: profiles, social: SocialSpy(failsDeleting: true),
                                   reminders: reminders, actions: actions)
        await viewModel.settings.deleteAccount()
        #expect(!profiles.deleted)
        #expect(reminders.scheduled.isEmpty)
        #expect(actions.log.isEmpty)
        #expect(!viewModel.settings.uiModel.isWorking)
    }

    @Test func reopeningEditors_discardsUnsavedDrafts() async {
        let viewModel = await make()
        viewModel.settings.editName.prepare()
        viewModel.settings.editName.updateName("Unsaved")
        viewModel.settings.editName.prepare()
        #expect(viewModel.settings.editName.uiModel.name == "Elisa")
        viewModel.settings.editPhone.prepare()
        viewModel.settings.editPhone.updateNational("123")
        viewModel.settings.editPhone.prepare()
        #expect(viewModel.settings.editPhone.uiModel.national == "912345678")
    }


    @Test func profileEdit_publishesHeaderMapAndSettings() async {
        let model = await make()
        var headerNames: [String] = []
        var mapNames: [String] = []
        var settingsNames: [String] = []
        let header = model.$uiModel.sink { headerNames.append($0.header.name) }
        let map = model.map.$uiModel.sink { mapNames.append($0.name) }
        let settings = model.settings.$uiModel.sink { settingsNames.append($0.name) }
        defer { header.cancel(); map.cancel(); settings.cancel() }
        #expect(await model.settings.editName.saveName("Lisa"))
        #expect(headerNames.last == "Lisa")
        #expect(mapNames.last == "Lisa")
        #expect(settingsNames.last == "Lisa")
    }

    @Test func YOU_R16_noReminder_opensWithNothingPicked() async {
        let reminder = await make().settings.reminder
        reminder.prepare()
        #expect(reminder.uiModel.draft.hour == nil && reminder.uiModel.draft.moment == nil)
        #expect(!reminder.uiModel.draft.isOff && !reminder.uiModel.draft.canSave)
    }

    @Test func reminderActions_publishTheEditableDraft() async {
        let model = await make()
        let reminder = model.settings.reminder
        reminder.prepare()
        reminder.pick(.dinner)
        reminder.toggle(2)
        #expect(reminder.uiModel.draft.canSave)
        #expect(reminder.uiModel.draft.reminder == Reminder(hour: 19, weekdays: [2]))
        reminder.turnOff()
        #expect(reminder.uiModel.draft.reminder == nil)
        #expect(reminder.uiModel.draft.canSave)
    }


    @Test func parentOwnsSavedChanges_withoutResettingAnOpenEditorDraft() async {
        let model = await make()
        model.settings.editName.prepare()
        model.settings.editName.updateName("Unsaved draft")
        let photo = Data([1, 2, 3])
        #expect(await model.settings.editPhoto.savePhoto(photo))
        #expect(model.contentModel.profile?.photo == photo)
        #expect(model.uiModel.header.photo == photo)
        #expect(model.settings.editName.uiModel.name == "Unsaved draft")
    }

    @Test func screenCallbacks_doNotRetainTheParent() async {
        var parent: YouViewModel? = await make()
        weak var released = parent
        let editor = parent?.settings.editName
        parent = nil
        #expect(released == nil)
        #expect(await editor?.saveName("Lisa") == false)
    }

}
