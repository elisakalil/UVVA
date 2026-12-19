import Combine
import Core
import Match
import Testing
@testable import Quizz

@MainActor
struct QuizViewModelTests {
    let maps = PalateMapRepositorySpy()

    private func makeViewModel(entry: QuizEntry = .firstMap, maps: PalateMapRepositorySpy? = nil,
                               analytics: any Analytics = NoopAnalytics(),
                               onExit: @escaping (QuizExit) -> Void = { _ in }) async -> QuizViewModel {
        let viewModel = QuizFactory(questions: QuestionRepositoryStub(), maps: maps ?? self.maps, analytics: analytics)
            .makeViewModel(entry: entry, firstName: "Elisa", coordinator: QuizCoordinator(entry: entry, onExit: onExit))
        await viewModel.load()
        return viewModel
    }

    private func answerAll(_ viewModel: QuizViewModel, with position: Int = 4) {
        viewModel.start()
        for _ in 0..<8 {
            viewModel.select(position)
            viewModel.next()
        }
    }

    // MARK: QUIZ-R06 · Intro

    @Test func QUIZ_R06_intro_greetsByFirstName() async {
        let viewModel = await makeViewModel()
        guard case let .intro(model) = viewModel.uiModel.screen else { Issue.record("not intro"); return }
        #expect(model.greeting == "Welcome, Elisa")
        #expect(model.button == "Read my palate")
        #expect(!model.canLeave)
    }

    // MARK: QUIZ-R07, R09, R11 · Leitura

    @Test func QUIZ_R07_firstReading_showsCounterAndAxis() async {
        let viewModel = await makeViewModel()
        viewModel.start()
        guard case let .reading(model) = viewModel.uiModel.screen else { Issue.record("not reading"); return }
        #expect(model.counter == "1 of 8")
        #expect(model.answer == nil)
        #expect(!model.canAdvance)
        #expect(model.button == "Next")
    }

    @Test func QUIZ_R09_changeQuestion_showsTheWordOfTheNewVersionAtTheSamePosition() async {
        let viewModel = await makeViewModel()
        viewModel.start()
        viewModel.select(6)
        guard case let .reading(first) = viewModel.uiModel.screen else { Issue.record("not reading"); return }
        viewModel.changeQuestion()
        // The words come from the QuizQuestions string catalog, so the test compares versions, not the text.
        guard case let .reading(changed) = viewModel.uiModel.screen else { Issue.record("not reading"); return }
        #expect(changed.index == first.index)
        #expect(changed.selection == 6)
        #expect(!changed.prompt.isEmpty && changed.prompt != first.prompt)
        #expect(changed.answer != nil && changed.answer != first.answer)
        // Three versions: two more changes bring the first one back, at the same position.
        viewModel.changeQuestion()
        viewModel.changeQuestion()
        guard case let .reading(back) = viewModel.uiModel.screen else { Issue.record("not reading"); return }
        #expect(back.prompt == first.prompt)
        #expect(back.answer == first.answer)
    }

    @Test func QUIZ_R11_lastReading_saysDrawTheMap() async {
        let viewModel = await makeViewModel()
        viewModel.start()
        for _ in 0..<7 {
            viewModel.select(2)
            viewModel.next()
        }
        guard case let .reading(model) = viewModel.uiModel.screen else { Issue.record("not reading"); return }
        #expect(model.button == "Draw the map")
    }

    // MARK: QUIZ-R18 · Keep e Read it again

    @Test func QUIZ_R18_readAgain_savesNothing() async {
        let viewModel = await makeViewModel()
        answerAll(viewModel)
        viewModel.readAgain()
        #expect(maps.savedMaps.isEmpty)
        guard case let .reading(model) = viewModel.uiModel.screen else { Issue.record("not reading"); return }
        #expect(model.index == 0)
        #expect(model.selection == nil)
    }

    @Test func QUIZ_R18_keep_savesTheMap_andOpensTheShareSheet() async {
        let viewModel = await makeViewModel()
        answerAll(viewModel, with: 5)
        await viewModel.keep()
        #expect(maps.savedMaps.count == 1)
        #expect(maps.savedMaps.first?[.oak] == WineRuler.value(of: 5, on: .oak))
        #expect(maps.savedAnswers.first?[.oak] == 5)
        guard case let .share(model) = viewModel.uiModel.screen else { Issue.record("not share"); return }
        #expect(model.loves.hasPrefix("Elisa drinks for"))
    }

    @Test func keep_whenSavingFails_staysOnTheMapWithAMessage() async {
        let failing = PalateMapRepositorySpy(fails: true)
        let viewModel = await makeViewModel(maps: failing)
        answerAll(viewModel)
        await viewModel.keep()
        guard case let .result(model) = viewModel.uiModel.screen else { Issue.record("not result"); return }
        #expect(model.failedToSave)
    }

    // MARK: QUIZ-R04a to R04c · Draw the map

    @Test func QUIZ_R04b_drawTheMap_showsTheMapSettledAmongTheWines() async {
        let wine = Wine(id: "w", name: "w", origin: "", profile: PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map {
            ($0, WineRuler.value(atPosition: 6, on: $0))
        })))
        let viewModel = QuizFactory(questions: QuestionRepositoryStub(), maps: maps, catalog: CatalogStub(wines: [wine]))
            .makeViewModel(entry: .firstMap, firstName: "Elisa", coordinator: QuizCoordinator(entry: .firstMap, onExit: { _ in }))
        await viewModel.load()
        answerAll(viewModel, with: 5)
        await viewModel.waitForMap()
        guard case let .result(model) = viewModel.uiModel.screen else { Issue.record("not result"); return }
        // Every axis moved toward the wine at 6, held within the band of the answer 5.
        for axis in PalateAxis.allCases {
            #expect(abs(model.map[axis] - WineRuler.value(atPosition: 6, on: axis)) < 1e-9)
        }
    }

    // MARK: Analytics (PLANO-ANALYTICS §5.3)

    @Test func analytics_aKeptMap_isAStartedAndCompletedQuiz() async {
        let analytics = RecordingAnalytics()
        let viewModel = await makeViewModel(analytics: analytics)
        answerAll(viewModel)
        await viewModel.keep()
        #expect(analytics.eventNames == ["quiz_started", "quiz_completed"])
        #expect(analytics.events.last?.parameters["is_redo"] == .text("false"))
        #expect(analytics.properties == [.hasMap(true)])
    }

    @Test func analytics_aMapThatFailsToSave_isNotCompleted() async {
        let analytics = RecordingAnalytics()
        let viewModel = await makeViewModel(maps: PalateMapRepositorySpy(fails: true), analytics: analytics)
        answerAll(viewModel)
        await viewModel.keep()
        #expect(analytics.eventNames == ["quiz_started"])
    }

    @Test func analytics_leavingARedoBeforeStarting_isNoAbandon() async {
        let analytics = RecordingAnalytics()
        let viewModel = await makeViewModel(entry: .redo, analytics: analytics)
        viewModel.leave()
        #expect(analytics.events.isEmpty)
    }

    // MARK: QUIZ-R25, R26 · Saídas

    @Test func QUIZ_R25_firstMap_finishGoesHomeWithTheTour() async {
        var exit: QuizExit?
        let viewModel = await makeViewModel(entry: .firstMap) { exit = $0 }
        answerAll(viewModel)
        await viewModel.keep()
        viewModel.finish()
        #expect(exit == .homeWithTour)
    }

    @Test func QUIZ_R25_redo_finishGoesToYouMap() async {
        var exit: QuizExit?
        let viewModel = await makeViewModel(entry: .redo) { exit = $0 }
        answerAll(viewModel)
        await viewModel.keep()
        viewModel.finish()
        #expect(exit == .youMap)
    }

    @Test func QUIZ_R26_firstMap_hasNoWayOut() async {
        var exit: QuizExit?
        let viewModel = await makeViewModel(entry: .firstMap) { exit = $0 }
        viewModel.leave()
        #expect(exit == nil)
    }

    @Test func QUIZ_R26_redo_leavingFromTheIntro_keepsTheMap() async {
        var exit: QuizExit?
        let viewModel = await makeViewModel(entry: .redo) { exit = $0 }
        viewModel.leave()
        #expect(exit == .youMap)
        #expect(maps.savedMaps.isEmpty)
    }

    @Test func uiModel_publishesReadingSelectionAndAdvance() async {
        let model = await makeViewModel()
        var screens: [QuizViewState] = []
        let subscription = model.$uiModel.sink { screens.append($0.screen) }
        defer { subscription.cancel() }
        model.start()
        model.select(4)
        model.next()
        #expect(screens.contains { screen in
            guard case let .reading(reading) = screen else { return false }
            return reading.index == 0 && reading.selection == 4 && reading.canAdvance
        })
        guard case let .reading(reading) = screens.last else {
            Issue.record("Expected reading"); return
        }
        #expect(reading.index == 1)
        #expect(reading.selection == nil)
    }

}
