import DesignSystem
import SwiftUI

/// multipleChoice, selectMultiple and trueFalse, as cards that sink under the finger. After "Check" the right option
/// fills green and reads "Correct", and a wrong pick fills coral, reads "Your pick" and shakes.
struct ChoiceStepView: View {
    var resources = LearnResourcesUIModel()
    var model: ChoiceUIModel
    var onTap: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuestionPrompt(prompt: model.prompt)
            if model.kind == .trueFalse {
                HStack(spacing: 12) {
                    ForEach(model.options) { option in trueFalse(option) }
                }
                .padding(.horizontal, 24)
            } else {
                VStack(spacing: 10) {
                    ForEach(model.options) { option in row(option) }
                }
                .padding(.horizontal, 24)
            }
        }
    }

    /// After a wrong pick the right answer comes a beat later, so the eye goes from the pick to the answer.
    private func reveal(_ option: OptionUIModel) -> Animation {
        let isLate = option.state == .correct && model.options.contains { $0.state == .wrong }
        return .easeOut(duration: 0.3).delay(isLate ? 0.15 : 0)
    }

    private func row(_ option: OptionUIModel) -> some View {
        let tone = LessonPalette.tone(option.state)
        let isMarked = option.state == .correct || option.state == .wrong
        return Button { onTap(option.id) } label: {
            HStack(spacing: 16) {
                if model.kind == .multiple {
                    RoundedRectangle(cornerRadius: 1)
                        .strokeBorder(option.state == .idle ? LessonPalette.ink.opacity(0.42) : tone, lineWidth: 0.5)
                        .background(RoundedRectangle(cornerRadius: 1).fill(option.state == .idle ? .clear : tone))
                        .frame(width: 12, height: 12)
                } else {
                    Text(option.number)
                        .font(UVVAFont.sans(15).monospacedDigit())
                        .foregroundStyle(option.state == .idle ? LessonPalette.dim : tone)
                        .frame(minWidth: 20, alignment: .leading)
                }
                Text(option.label)
                    .font(UVVAFont.sans(16, isMarked ? .medium : .regular))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isMarked, model.kind == .single {
                    Text(option.state == .correct ? resources.correctText.uppercased()
                                                  : resources.yourPickText.uppercased())
                        .font(UVVAFont.sans(10))
                        .tracking(1.6)
                }
            }
            .foregroundStyle(tone)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(minHeight: 60)
            .background(card(option.state))
            .animation(reveal(option), value: option.state)
            .lessonBreath(option.state == .correct)
            .lessonShake(option.state == .wrong)
            .contentShape(RoundedRectangle(cornerRadius: Self.radius))
        }
        .buttonStyle(LessonPressStyle())
        .accessibilityAddTraits(option.state == .selected ? .isSelected : [])
    }

    private func trueFalse(_ option: OptionUIModel) -> some View {
        let tone = LessonPalette.tone(option.state)
        return Button { onTap(option.id) } label: {
            VStack(alignment: .leading, spacing: 34) {
                Circle()
                    .fill(option.state == .idle ? .clear : tone)
                    .overlay(Circle().strokeBorder(option.state == .idle ? LessonPalette.ink.opacity(0.32) : .clear, lineWidth: 1))
                    .frame(width: 28, height: 28)
                Text(option.label).font(UVVAFont.sans(34, .ultraLight)).tracking(-1.2)
            }
            .foregroundStyle(tone)
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, minHeight: 156, alignment: .topLeading)
            .background(card(option.state))
            .animation(reveal(option), value: option.state)
            .lessonBreath(option.state == .correct)
            .lessonShake(option.state == .wrong)
            .contentShape(RoundedRectangle(cornerRadius: Self.radius))
        }
        .buttonStyle(LessonPressStyle(scale: 0.95))
        .accessibilityAddTraits(option.state == .selected ? .isSelected : [])
    }

    private static let radius: CGFloat = 18

    /// The card behind an option: clear with a hairline at rest, then filled in the colour of its state.
    private func card(_ state: OptionState) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        let tone = LessonPalette.tone(state)
        return shape
            .fill(state == .idle ? Color.clear : tone.opacity(0.16))
            .overlay(shape.strokeBorder(state == .idle ? LessonPalette.ink.opacity(0.26) : tone,
                                        lineWidth: state == .idle ? 1 : 1.5))
    }
}
