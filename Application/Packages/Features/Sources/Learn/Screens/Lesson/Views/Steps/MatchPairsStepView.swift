import DesignSystem
import SwiftUI

/// matchPairs (LEARN-R18), as a game: large rounded tiles in two columns, row by row the same height. A picked tile
/// lights up, a pair turns green, breathes and fades away, and a wrong match shakes. No hint and no counter to read:
/// the tiles that are left say what is left to do.
struct MatchPairsStepView: View {
    var resources = LearnResourcesUIModel()
    var model: MatchPairsUIModel
    var onTapLeft: (Int) -> Void
    var onTapRight: (Int) -> Void

    private static let radius: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuestionPrompt(prompt: model.prompt)
            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                ForEach(Array(zip(model.left, model.right)), id: \.0.id) { left, right in
                    GridRow {
                        tile(left, action: onTapLeft)
                        tile(right, action: onTapRight)
                    }
                }
            }
            .padding(.horizontal, 24)
            // The status stays for VoiceOver; on screen the tiles say it.
            .accessibilityHint(Text(model.status))
        }
    }

    private func tile(_ term: OptionUIModel, action: @escaping (Int) -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        let isPicked = term.state == .selected
        let isMatched = term.state == .correct
        let tone = LessonPalette.tone(term.state)
        return Button { action(term.id) } label: {
            Text(term.label)
                .font(UVVAFont.sans(17, isPicked ? .medium : .regular))
                .multilineTextAlignment(.center)
                .foregroundStyle(isPicked ? LessonPalette.wine : tone)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: 68, maxHeight: .infinity)
                .background(shape.fill(isPicked ? LessonPalette.ink : term.state == .idle ? .clear : tone.opacity(0.16)))
                .overlay(shape.strokeBorder(term.state == .idle ? LessonPalette.ink.opacity(0.26) : isPicked ? .clear : tone,
                                            lineWidth: term.state == .idle ? 1 : 1.5))
                .scaleEffect(isPicked ? 1.03 : 1)
                .animation(.spring(duration: 0.3, bounce: 0.4), value: term.state)
                .lessonBreath(isMatched)
                .lessonShake(term.state == .wrong)
                // A pair, once it has turned green, steps back so the eye goes to the tiles still to match.
                .opacity(isMatched ? 0.38 : 1)
                .animation(.easeOut(duration: 0.4).delay(isMatched ? 0.45 : 0), value: isMatched)
                .contentShape(shape)
        }
        .buttonStyle(LessonPressStyle(scale: 0.95))
        .disabled(isMatched)
    }
}
