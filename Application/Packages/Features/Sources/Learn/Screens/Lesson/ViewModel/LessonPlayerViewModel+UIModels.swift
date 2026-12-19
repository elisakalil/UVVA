import Core
import Foundation

/// What the player draws, built from the lesson and the drafts.
extension LessonPlayerViewModel {
    private static let lessonWordFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: Bundle.main.preferredLocalizations.first == "pt-BR" ? "pt_BR" : "en_US")
        formatter.numberStyle = .spellOut
        return formatter
    }()

    private static func word(_ number: Int) -> String {
        (lessonWordFormatter.string(from: NSNumber(value: number)) ?? String(number)).uppercased()
    }

    static func two(_ number: Int) -> String { String(format: "%02d", number) }

    var cover: LessonCoverUIModel {
        let summary = lesson.summary
        return LessonCoverUIModel(
            eyebrow: course.title,
            number: Self.two(summary.order),
            title: summary.title,
            subtitle: summary.subtitle,
            minutes: "\(summary.minutes)",
            xp: "\(summary.xp)",
            steps: "\(lesson.steps.count)",
            objectives: summary.objectives,
            position: String(localized: "LESSON\n\(Self.word(summary.order))\nOF \(Self.word(course.lessons.count))", bundle: .module),
            order: summary.order,
            total: course.lessons.count,
            lessonOfTotal: String(localized: "Lesson \(summary.order) of \(course.lessons.count)", bundle: .module)
        )
    }

    var header: StepHeaderUIModel {
        let total = lesson.steps.count
        let isSummary = if case .summary = step { true } else { false }
        let current = stepIndex.flatMap { isSummary ? nil : $0 }
        return StepHeaderUIModel(
            brand: current == nil ? "UVVA" : String(localized: "Lesson \(lesson.summary.order)", bundle: .module),
            title: lesson.summary.title,
            current: current,
            total: total,
            counter: current.map { "\(Self.two($0 + 1)) / \(Self.two(total))" } ?? "",
            backLeaves: playerState == .cover && isFirst
        )
    }

    var stepModel: StepUIModel? {
        guard let index = stepIndex, let step else { return nil }
        let draft = draft(index)
        switch step {
        case let .concept(title, body, highlight):
            return .concept(title: title, body: body, highlight: highlight)
        case let .tip(body):
            return .tip(body: body)
        case let .multipleChoice(prompt, options, answer, _):
            return .choice(ChoiceUIModel(kind: .single, prompt: prompt,
                                         options: choices(options, right: [answer], draft: draft, numbered: true, order: choiceOrders[index])))
        case let .selectMultiple(prompt, options, answers, _):
            return .choice(ChoiceUIModel(kind: .multiple, prompt: prompt,
                                         options: choices(options, right: answers, draft: draft, numbered: false, order: choiceOrders[index])))
        case let .trueFalse(prompt, answer, _):
            let labels = [String(localized: "True", bundle: .module), String(localized: "False", bundle: .module)]
            return .choice(ChoiceUIModel(kind: .trueFalse, prompt: prompt, options: choices(labels, right: [answer ? 0 : 1], draft: draft, numbered: false)))
        case let .fillBlank(prompt, options, answer, _, _):
            let parts = prompt.components(separatedBy: "____")
            let wordState: OptionState = draft.isChecked ? (draft.word == answer ? .correct : .wrong)
                : draft.word == nil ? .idle : .selected
            return .fillBlank(FillBlankUIModel(
                before: parts.first ?? prompt,
                after: parts.dropFirst().joined(separator: "____"),
                word: draft.word,
                wordState: wordState,
                options: options.enumerated().map { index, word in
                    let state: OptionState = draft.isChecked
                        ? (word == answer ? .correct : word == draft.word ? .wrong : .idle)
                        : (word == draft.word ? .selected : .idle)
                    return OptionUIModel(id: index, number: "", label: word, state: state)
                }))
        case let .ordering(prompt, items, _):
            return .ordering(OrderingUIModel(
                prompt: prompt,
                placed: draft.placed.enumerated().map { position, item in
                    let state: OptionState = draft.isChecked ? (item == position ? .correct : .wrong) : .selected
                    return OptionUIModel(id: item, number: Self.two(position + 1), label: items[item], state: state, key: item)
                },
                total: items.count,
                bank: draft.order.map { item in
                    OptionUIModel(id: item, number: "", label: items[item], state: .idle, key: item)
                },
                placedKeys: Set(draft.placed),
                isChecked: draft.isChecked))
        case let .matchPairs(prompt, pairs, _):
            let shuffled = SeededShuffle.order(count: pairs.count, seed: SeededShuffle.seed(lessonID: lesson.id, step: index))
            func state(_ pair: Int, isLeft: Bool) -> OptionState {
                if draft.links.contains(pair) { return .correct }
                if let miss = draft.miss, (isLeft ? miss.left : miss.right) == pair { return .wrong }
                return isLeft && draft.pickedLeft == pair ? .selected : .idle
            }
            return .matchPairs(MatchPairsUIModel(
                prompt: prompt,
                left: pairs.enumerated().map { OptionUIModel(id: $0.offset, number: "", label: $0.element.left, state: state($0.offset, isLeft: true)) },
                right: shuffled.map { OptionUIModel(id: $0, number: "", label: pairs[$0].right, state: state($0, isLeft: false)) },
                status: draft.miss != nil
                    ? String(localized: "Not a pair. Try again.", bundle: .module)
                    : "",
                isMiss: draft.miss != nil))
        case let .summary(_, points):
            return .summary(summary(points: points))
        }
    }

    private func choices(_ labels: [String], right: Set<Int>, draft: StepDraft, numbered: Bool,
                         order: [Int]? = nil) -> [OptionUIModel] {
        (order ?? Array(labels.indices)).enumerated().map { position, index in
            let state: OptionState = draft.isChecked
                ? (right.contains(index) ? .correct : draft.selection.contains(index) ? .wrong : .idle)
                : (draft.selection.contains(index) ? .selected : .idle)
            return OptionUIModel(id: index, number: numbered ? Self.two(position + 1) : "", label: labels[index], state: state)
        }
    }

    /// LEARN-R19
    private func summary(points: [String]) -> LessonSummaryUIModel {
        let next = course.lesson(after: lesson.summary)
        return LessonSummaryUIModel(
            toast: toast.word,
            toastMeaning: String(localized: "means “cheers” in \(toast.language)", bundle: .module),
            completion: String(localized: "Lesson complete +\(lesson.summary.xp) XP", bundle: .module),
            xp: lesson.summary.xp,
            order: lesson.summary.order,
            total: course.lessons.count,
            moduleProgress: String(localized: "\(lesson.summary.order) of \(course.lessons.count) lessons", bundle: .module),
            points: points,
            nextEyebrow: next == nil ? String(localized: "Module complete", bundle: .module) : String(localized: "Next lesson", bundle: .module),
            nextTitle: next?.title ?? course.title
        )
    }

    var footer: PlayerFooterUIModel {
        guard let index = stepIndex, let step else {
            return .button(title: String(localized: "Begin lesson", bundle: .module), isEnabled: true)
        }
        let draft = draft(index)
        switch step {
        case .concept:
            return .button(title: String(localized: "Continue", bundle: .module), isEnabled: true)
        case .tip:
            return .button(title: String(localized: "Got it", bundle: .module), isEnabled: true)
        case .summary:
            return .button(title: course.lesson(after: lesson.summary) == nil
                           ? String(localized: "Finish module", bundle: .module)
                           : String(localized: "Next lesson", bundle: .module), isEnabled: true)
        case let .matchPairs(_, pairs, _):
            return .button(title: String(localized: "Continue", bundle: .module),
                           isEnabled: draft.isChecked && draft.links.count == pairs.count)
        default:
            guard draft.isChecked, let answer = LessonGrader.answer(step, draft) else {
                if Self.answersOnTap(step) { return .hidden }
                return .button(title: String(localized: "Check", bundle: .module), isEnabled: LessonGrader.canCheck(step, draft))
            }
            let isCorrect = LessonGrader.isCorrect(step, answer)
            return .feedback(FeedbackUIModel(
                isCorrect: isCorrect,
                title: isCorrect ? correctTitle(index) : String(localized: "Not quite", bundle: .module),
                text: LessonGrader.brief(step, answer)))
        }
    }

    /// A right answer's title: the run of right answers once there are two in a row, otherwise one of a few words in
    /// turn, so the praise does not repeat itself.
    private func correctTitle(_ index: Int) -> String {
        let streak = rightAnswersInARow(through: index)
        if streak >= 2 { return String(localized: "\(streak) in a row", bundle: .module) }
        let titles = [String(localized: "Correct", bundle: .module),
                      String(localized: "Exactly", bundle: .module),
                      String(localized: "Nicely done", bundle: .module)]
        return titles[index % titles.count]
    }

    /// How many questions in a row, ending at `index`, were checked and right. Concepts and tips do not break the run.
    private func rightAnswersInARow(through index: Int) -> Int {
        var count = 0
        for position in stride(from: index, through: 0, by: -1) {
            let step = lesson.steps[position]
            guard step.isQuestion else { continue }
            let draft = draft(position)
            guard draft.isChecked, let answer = LessonGrader.answer(step, draft), LessonGrader.isCorrect(step, answer)
            else { break }
            count += 1
        }
        return count
    }
}
