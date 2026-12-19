import DesignSystem
import SwiftUI

/// ordering, like building a sentence: numbered empty places on top, the shuffled tiles in a bank below. Tapping a
/// tile flies it to the next empty place and the bank closes up behind it; tapping a placed tile flies it back to its
/// spot in the bank. Placing the last tile checks the answer at once: each place
/// turns green or coral, and a wrong one shakes.
struct OrderingStepView: View {
    var model: OrderingUIModel
    var onTap: (Int) -> Void

    @Namespace private var tiles
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let radius: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuestionPrompt(prompt: model.prompt)
            VStack(spacing: 8) {
                ForEach(0..<model.total, id: \.self) { position in place(position) }
            }
            .padding(.horizontal, 24)

            FlowLayout(spacing: 8) {
                ForEach(model.bank.filter { !model.placedKeys.contains($0.key) }) { tile in
                    tileButton(tile, fill: false)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 36)
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.38, bounce: 0.25), value: model.placed)
    }

    /// A numbered place of the answer: an empty soft well, or holding its tile.
    private func place(_ position: Int) -> some View {
        HStack(spacing: 12) {
            Text(String(format: "%02d", position + 1))
                .font(UVVAFont.sans(11).monospacedDigit())
                .foregroundStyle(position <= model.placed.count ? LessonPalette.ink.opacity(0.85) : LessonPalette.dim)
                .frame(width: 20, alignment: .leading)
            if position < model.placed.count {
                let tile = model.placed[position]
                tileButton(tile, fill: true)
                    .lessonBreath(tile.state == .correct)
                    .lessonShake(tile.state == .wrong)
            } else {
                emptyPlace(isNext: position == model.placed.count)
            }
        }
    }

    /// A quiet, filled well with no outline. The next place to fill gets a solid hairline and a little more light,
    /// so the eye knows where the tapped tile will land; the highlight moves down with the spring as tiles are placed.
    private func emptyPlace(isNext: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        return shape
            .fill(LessonPalette.ink.opacity(isNext ? 0.08 : 0.04))
            .overlay(shape.strokeBorder(LessonPalette.ink.opacity(isNext ? 0.35 : 0), lineWidth: 1))
            .frame(maxWidth: .infinity, minHeight: 50)
            .accessibilityHidden(true)
    }

    private func tileButton(_ tile: OptionUIModel, fill: Bool) -> some View {
        Button { onTap(tile.key) } label: {
            label(tile)
                .frame(maxWidth: fill ? .infinity : nil, alignment: .leading)
                .background(background(tile.state))
                .matchedGeometryEffect(id: tile.key, in: tiles)
        }
        .buttonStyle(LessonPressStyle(scale: 0.94))
        .disabled(model.isChecked)
    }

    private func label(_ tile: OptionUIModel) -> some View {
        Text(tile.label)
            .font(UVVAFont.sans(16))
            .foregroundStyle(tile.state == .idle || tile.state == .selected ? LessonPalette.ink : LessonPalette.tone(tile.state))
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(minHeight: 50)
    }

    /// Clear with a hairline in the bank and while placed; green or coral once checked.
    private func background(_ state: OptionState) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        let isMarked = state == .correct || state == .wrong
        let tone = LessonPalette.tone(state)
        return shape
            .fill(isMarked ? tone.opacity(0.16) : .clear)
            .overlay(shape.strokeBorder(isMarked ? tone : LessonPalette.ink.opacity(state == .selected ? 0.5 : 0.3),
                                        lineWidth: isMarked ? 1.5 : 1))
    }
}
