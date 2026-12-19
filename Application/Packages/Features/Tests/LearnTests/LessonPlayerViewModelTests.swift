import Core
import Foundation
import Testing
@testable import Learn

@MainActor
struct LessonPlayerViewModelTests {
    let course = Fixture.course("grape-tannat", lessons: 2)
    let learning = LearningSpy()

    func player(_ lessonIndex: Int = 0, progress: LessonProgress? = nil, startStep: Int? = nil, isFirst: Bool = true,
                onExit: @escaping (LessonPlayerViewModel.Exit) -> Void = { _ in }) -> LessonPlayerViewModel {
        let summary = course.lessons[lessonIndex]
        let saved = progress ?? startStep.map {
            LessonProgress(lessonID: summary.id, courseID: course.id, currentStep: $0, lastOpenedAt: Fixture.day)
        }
        return LessonPlayerViewModel(course: course, lesson: Lesson(summary: summary, steps: Fixture.steps(review: summary.isReview)),
                                     progress: saved, isFirst: isFirst, saveProgressUseCase: SaveLessonProgressUseCase(learning: learning),
                                     now: { Fixture.day },
                                     pickToast: { _ in 0 }, onCompleted: { nil }, onExit: onExit)
    }

    /// Plays to the Summary, answering the two questions; `right` decides how.
    func playToSummary(_ player: LessonPlayerViewModel, right: Bool) {
        player.begin()
        player.primary()                    // concept
        player.primary()                    // concept
        player.tapOption(right ? 2 : 0)     // multipleChoice, answer 2: checked on the tap
        player.primary()                    // Continue
        player.primary()                    // tip
        player.tapOption(right ? 0 : 1)     // trueFalse, answer True: checked on the tap
        player.primary()                    // Continue, onto the Summary
    }

    // MARK: LEARN-R12 · Capa

    @Test func LEARN_R12_cover_showsTheLessonAndItsObjectives() {
        let cover = player(1).cover
        #expect(cover.number == "02")
        #expect(cover.xp == "15")
        #expect(cover.steps == "6")
    }

    // MARK: LEARN-R14 · Sair e retomar

    @Test func LEARN_R14_leavingAtStepFive_savesTheStepAndAnswers() async throws {
        let player = player()
        player.begin()
        player.primary()
        player.primary()
        player.tapOption(2)
        player.primary()
        player.primary()
        player.close()
        try await player.saveOnExit()
        let saved = learning.saved["grape-tannat-l01"]
        #expect(saved?.currentStep == 4)
        #expect(saved?.answers == [2: .options([2])])
        #expect(saved?.isCompleted == false)
    }

    @Test func LEARN_R14_leavingTheCoverWithoutBeginning_savesNothing() async throws {
        let player = player()
        player.close()
        try await player.saveOnExit()
        #expect(learning.saved["grape-tannat-l01"] == nil)
        #expect(player.progressSnapshot == nil)
    }

    @Test func LEARN_R14_beginningThenLeavingFromTheCover_savesTheLesson() async throws {
        let player = player()
        player.begin()
        player.back()
        try await player.saveOnExit()
        #expect(learning.saved["grape-tannat-l01"]?.currentStep == -1)
    }

    @Test func LEARN_R14_back_goesToThePreviousScreen_andLeavesOnlyFromTheCover() {
        var exits: [LessonPlayerViewModel.Exit] = []
        let player = player { exits.append($0) }
        player.begin()
        player.primary()
        player.back()
        #expect(player.stepIndex == 0)
        #expect(player.header.backLeaves == false)
        player.back()
        #expect(player.playerState == .cover)
        #expect(player.header.backLeaves)
        #expect(exits.isEmpty)
        player.back()
        #expect(exits == [.close])
    }

    @Test func LEARN_R14_back_inAResumedLesson_goesToTheStepBefore_neverLeaves() {
        var exits: [LessonPlayerViewModel.Exit] = []
        let player = player(startStep: 3) { exits.append($0) }
        player.primary()
        player.back()
        #expect(player.stepIndex == 3)
        player.back()
        #expect(player.stepIndex == 2)
        #expect(player.header.backLeaves == false)
        player.back()
        player.back()
        player.back()
        #expect(player.playerState == .cover)
        #expect(exits.isEmpty)
    }

    @Test func LEARN_R14_back_fromTheFirstScreenOfALessonOpenedFromAnother_returnsToIt() {
        var exits: [LessonPlayerViewModel.Exit] = []
        let player = player(1, isFirst: false) { exits.append($0) }
        #expect(player.header.backLeaves == false)
        player.back()
        #expect(exits == [.back])
    }

    @Test func LEARN_R14_back_savesTheDisplayedStepOnExit() async throws {
        let player = player()
        player.begin()
        player.primary()
        player.primary()
        player.back()
        try await player.saveOnExit()
        #expect(player.stepIndex == 1)
        #expect(learning.saved["grape-tannat-l01"]?.currentStep == 1)
    }

    @Test func LEARN_R14_reopened_startsAtTheSavedStepWithItsAnswers() {
        let saved = LessonProgress(lessonID: "grape-tannat-l01", courseID: course.id, currentStep: 4,
                                   answers: [2: .options([0])], lastOpenedAt: Fixture.day)
        let player = player(progress: saved, startStep: 4)
        #expect(player.stepIndex == 4)
        #expect(player.draft(2).isChecked)
    }

    // MARK: LEARN-R13 · Progresso

    @Test func LEARN_R13_header_countsTheStepsUpToTheCurrentOne() {
        let player = player()
        player.begin()
        player.primary()
        #expect(player.header.current == 1)
        #expect(player.header.counter == "02 / 06")
    }

    // MARK: LEARN-R17 · Errar não impede avançar

    @Test func LEARN_R17_wrongAnswer_continueMovesOn() {
        let player = player()
        player.begin()
        player.primary()
        player.primary()
        #expect(player.footer == .hidden)
        player.tapOption(0)
        guard case let .feedback(feedback) = player.footer else { Issue.record("No feedback"); return }
        #expect(!feedback.isCorrect)
        #expect(feedback.title == "Not quite")
        player.tapOption(2) // locked after Check
        #expect(player.draft(2).selection == [0])
        player.primary()
        #expect(player.stepIndex == 3)
    }

    // MARK: LEARN-R19 · Resumo

    @Test func LEARN_R19_summary_saysCheers_andShowsTheXP() {
        let player = player()
        player.begin()
        player.primary()
        player.primary()
        player.tapOption(0)                 // wrong
        player.primary()
        player.primary()
        player.tapOption(0)                 // right
        player.primary()
        guard case let .summary(summary) = player.stepModel else { Issue.record("Not on the Summary"); return }
        #expect(summary.completion == "Lesson complete +15 XP")
        #expect(summary.toast == "Santé")
        #expect(summary.xp == 15)
        #expect(summary.toastMeaning == "means “cheers” in French")
        #expect(summary.nextTitle == "Lesson 2")
        #expect(player.footer == .button(title: "Next lesson", isEnabled: true))
    }

    @Test func LEARN_R19_summary_movesOnByItselfOnce_andNeverCountsMistakes() {
        var exits: [LessonPlayerViewModel.Exit] = []
        let player = player { exits.append($0) }
        playToSummary(player, right: true)
        guard case let .summary(summary) = player.stepModel else { Issue.record("Not on the Summary"); return }
        #expect(summary.xp == 15)
        #expect(summary.moduleProgress == "1 of 2 lessons")
        player.autoContinue()
        player.autoContinue()
        #expect(exits.filter { $0 == .finish }.count == 1)
    }

    @Test func LEARN_R19_lastLesson_buttonSaysFinishModule() {
        let player = player(1)
        player.begin()
        for _ in 0..<12 where player.stepIndex != 5 {
            if player.footer == .hidden || player.footer == .button(title: "Check", isEnabled: false),
               let index = player.stepIndex {
                switch player.lesson.steps[index] {
                case .fillBlank: player.tapWord("must")
                case let .ordering(_, items, _): items.indices.forEach { player.tapOrderItem($0) }
                default: player.tapOption(0)
                }
            }
            player.primary()
        }
        #expect(player.stepIndex == 5)
        #expect(player.footer == .button(title: "Finish module", isEnabled: true))
    }

    // MARK: LEARN-R21, SHARED-R15 · XP e conclusão

    @Test func LEARN_R21_reachingTheSummaryWithNoRightAnswers_earns15XP() async throws {
        let player = player()
        playToSummary(player, right: false)
        #expect(learning.saved.isEmpty)
        try await player.saveOnExit()
        let saved = learning.saved["grape-tannat-l01"]
        #expect(saved?.completedAt == Fixture.day)
        #expect(saved?.xp == 15)
    }

    // MARK: LEARN-R19a · Revisão

    @Test func LEARN_R19a_reviewingACompletedLesson_startsOnTheCover_andEarnsItsXPAgain() async throws {
        let done = LessonProgress(lessonID: "grape-tannat-l01", courseID: course.id, currentStep: 5,
                                  answers: [2: .options([2])],
                                  completedAt: Fixture.day.addingTimeInterval(-86_400), lastOpenedAt: Fixture.day, xp: 15)
        let player = player(progress: done)
        #expect(player.isReview)
        #expect(player.playerState == .cover)
        #expect(player.drafts.isEmpty)
        player.begin()
        player.close()
        try await player.saveOnExit()
        #expect(learning.saved[done.lessonID] == nil)
        playToSummary(player, right: true)
        #expect(!player.hasSavedSummary)
        try await player.saveOnExit()
        let saved = try #require(learning.saved[done.lessonID])
        #expect(saved.xp == 30)
        #expect(saved.completedAt == done.completedAt)
        #expect(saved.currentStep == done.currentStep)
        #expect(saved.answers == done.answers)
        #expect(player.hasSavedSummary)
        // Once per opening: leaving again adds nothing.
        try await player.saveOnExit()
        #expect(learning.saved[done.lessonID]?.xp == 30)
        guard case let .summary(summary) = player.stepModel else { Issue.record("Not on the Summary"); return }
        #expect(summary.completion == "Lesson complete +15 XP")
    }

    // MARK: LEARN-R18 · matchPairs

    @Test func LEARN_R18_wrongPair_countsAndShowsNotAPair() {
        let pairs = [MatchPair(left: "A", right: "1"), MatchPair(left: "B", right: "2")]
        let summary = course.lessons[0]
        let player = LessonPlayerViewModel(
            course: course, lesson: Lesson(summary: summary, steps: [.matchPairs(prompt: "Match", pairs: pairs, explanation: nil),
                                                                    .summary(title: "", points: [])]),
            progress: LessonProgress(lessonID: summary.id, courseID: course.id, currentStep: 0, lastOpenedAt: Fixture.day), saveProgressUseCase: SaveLessonProgressUseCase(learning: learning), onCompleted: { nil }, onExit: { _ in })
        player.tapLeft(0)
        player.tapRight(1)
        guard case let .matchPairs(model) = player.stepModel else { Issue.record("Not matchPairs"); return }
        #expect(model.status == "Not a pair. Try again.")
        player.tapLeft(0)
        player.tapRight(0)
        #expect(player.footer == .button(title: "Continue", isEnabled: false))
        player.primary()
        #expect(player.stepIndex == 0)
        player.tapLeft(1)
        player.tapRight(1)
        #expect(player.footer == .button(title: "Continue", isEnabled: true))
        guard case let .matchPairs(completed) = player.stepModel else { Issue.record("No match pairs"); return }
        #expect(completed.status.isEmpty)
        player.primary()
        #expect(player.stepIndex == 1)
    }

    // MARK: Sensory feedback

    @Test func sensory_pickingASingleAnswer_checksItAtOnce_andTheSamePickAgainIsSilent() {
        let player = player(startStep: 2)
        player.tapOption(0)
        #expect(player.sensory?.cue == .wrong)
        guard case .feedback = player.footer else { Issue.record("No feedback on the tap"); return }
        let id = player.sensory?.id
        player.tapOption(0)
        #expect(player.sensory?.id == id)
    }

    @Test func feedback_twoRightAnswersInARow_sayTheRun() {
        let player = player()
        player.begin()
        player.primary()
        player.primary()
        player.tapOption(2)                 // right
        player.primary()
        player.primary()
        player.tapOption(0)                 // right again
        guard case let .feedback(feedback) = player.footer else { Issue.record("No feedback"); return }
        #expect(feedback.isCorrect)
        #expect(feedback.title == "2 in a row")
    }

    @Test func sensory_check_feelsRightOrWrong() {
        let right = player(startStep: 2)
        right.tapOption(2)
        #expect(right.sensory?.cue == .correct)
        let wrong = player(startStep: 2)
        wrong.tapOption(0)
        #expect(wrong.sensory?.cue == .wrong)
        // Taps after Check change nothing, so nothing is felt.
        let id = wrong.sensory?.id
        wrong.tapOption(1)
        #expect(wrong.sensory?.id == id)
    }

    @Test func sensory_reachingTheSummary_isTheToast() {
        let player = player()
        playToSummary(player, right: true)
        #expect(player.isSummary)
        #expect(player.uiModel.sensory?.cue == .toast)
    }

    @Test func ordering_tilesGoToTheNextPlace_comeBack_andTheLastOneChecks() {
        let player = player(1, startStep: 4)
        player.tapOrderItem(1)
        #expect(player.sensory?.cue == .select)
        #expect(player.draft(4).placed == [1])
        player.tapOrderItem(1)
        #expect(player.sensory?.cue == .swap)
        #expect(player.draft(4).placed.isEmpty)
        #expect(player.footer == .hidden)
        for item in 0..<4 { player.tapOrderItem(item) }
        guard case let .feedback(feedback) = player.footer else { Issue.record("Not checked on the last tile"); return }
        #expect(feedback.isCorrect)
        #expect(player.sensory?.cue == .correct)
    }

    @Test func sensory_matchPairs_missPairAndLastPair() {
        let pairs = [MatchPair(left: "A", right: "1"), MatchPair(left: "B", right: "2")]
        let summary = course.lessons[0]
        let player = LessonPlayerViewModel(
            course: course, lesson: Lesson(summary: summary, steps: [.matchPairs(prompt: "Match", pairs: pairs, explanation: nil),
                                                                    .summary(title: "", points: [])]),
            progress: LessonProgress(lessonID: summary.id, courseID: course.id, currentStep: 0, lastOpenedAt: Fixture.day),
            saveProgressUseCase: SaveLessonProgressUseCase(learning: learning), onCompleted: { nil }, onExit: { _ in })
        player.tapLeft(0)
        player.tapRight(1)
        #expect(player.sensory?.cue == .miss)
        player.tapLeft(0)
        player.tapRight(0)
        #expect(player.sensory?.cue == .pair)
        player.tapLeft(1)
        player.tapRight(1)
        #expect(player.sensory?.cue == .correct)
    }
}
