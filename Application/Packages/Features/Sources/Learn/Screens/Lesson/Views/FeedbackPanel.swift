import DesignSystem
import SwiftUI

/// After "Check": a panel rises from the bottom in the answer's colour, with a mark that pops in (right) or shakes
/// (wrong), the title in light type, one short line, and "Continue" in the same colour (LEARN-R17).
struct FeedbackPanel: View {
    var resources = LearnResourcesUIModel()
    var model: FeedbackUIModel
    var onContinue: () -> Void
    @State private var isShown = false

    private var tone: Color { model.isCorrect ? LessonPalette.correct : LessonPalette.wrong }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(tone)
                    Image(systemName: model.isCorrect ? "checkmark" : "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(LessonPalette.wine)
                }
                .frame(width: 34, height: 34)
                .lessonPop(isShown)
                Text(model.title)
                    .font(UVVAFont.sans(26, .light))
                    .tracking(-0.5)
                    .foregroundStyle(tone)
                    .lessonRise(isShown, delay: 0.05)
            }
            .lessonShake(isShown && !model.isCorrect)
            .accessibilityElement(children: .combine)
            if !model.text.isEmpty {
                Text(model.text)
                    .font(UVVAFont.sans(17, .thin))
                    .lineSpacing(4)
                    .foregroundStyle(LessonPalette.ink.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                    .lessonRise(isShown, delay: 0.1)
            }
            LessonButton(title: resources.continueText, style: .tinted(tone), action: onContinue)
                .padding(.top, 8)
                .lessonRise(isShown, delay: 0.16)
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(tone.opacity(0.15))
                .overlay(alignment: .top) {
                    UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                        .strokeBorder(tone.opacity(0.4), lineWidth: 1)
                        .mask(alignment: .top) { Rectangle().frame(height: 30) }
                }
                .ignoresSafeArea(edges: .bottom)
        }
        .onAppear { isShown = true }
    }
}
