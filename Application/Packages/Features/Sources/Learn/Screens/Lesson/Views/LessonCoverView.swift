import DesignSystem
import SwiftUI

/// The lesson's invitation (LEARN-R12): where it sits in the module, its title and one line on its angle, what it
/// costs and gives, and the module's path with this lesson glowing. Little to read: the objectives live in the
/// Summary, as what was learned, so the two screens never say the same thing.
struct LessonCoverView: View {
    var resources = LearnResourcesUIModel()
    var model: LessonCoverUIModel

    @State private var isShown = false
    @State private var glows = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.lessonOfTotal.uppercased())
                .font(UVVAFont.sans(11, .medium))
                .tracking(2.4)
                .foregroundStyle(LessonPalette.accent)
                .lessonRise(isShown)

            Text(model.title)
                .font(UVVAFont.sans(44, .light))
                .tracking(-1.6)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .lessonRise(isShown, delay: 0.06)

            if !model.subtitle.isEmpty {
                Text(model.subtitle)
                    .font(UVVAFont.sans(20))
                    .lineSpacing(4)
                    .foregroundStyle(LessonPalette.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                    .lessonRise(isShown, delay: 0.12)
            }

            HStack(spacing: 8) {
                pill(icon: "clock", text: "\(model.minutes) min")
                pill(icon: "sparkle", text: "+\(model.xp) \(resources.xpText)")
            }
            .padding(.top, 28)
            .lessonRise(isShown, delay: 0.18)

            if model.total > 1 {
                path
                    .padding(.top, 56)
                    .lessonRise(isShown, delay: 0.26)
            }
        }
        .padding(.horizontal, 24)
        .foregroundStyle(LessonPalette.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            isShown = true
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true).delay(0.6)) { glows = true }
        }
    }

    /// Clear, with a hairline: the cost and the reward at a glance.
    private func pill(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
            Text(text).font(UVVAFont.sans(13, .medium))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .overlay(Capsule().strokeBorder(LessonPalette.ink.opacity(0.3), lineWidth: 1))
    }

    /// One stop per lesson of the module, joined by a hairline: this one large, in grape, glowing.
    private var path: some View {
        HStack(spacing: 0) {
            ForEach(1...model.total, id: \.self) { order in
                stop(order)
                if order < model.total {
                    Rectangle()
                        .fill(LessonPalette.ink.opacity(order < model.order ? 0.6 : 0.22))
                        .frame(maxWidth: 40)
                        .frame(height: 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement()
        .accessibilityLabel(Text(model.lessonOfTotal))
    }

    @ViewBuilder private func stop(_ order: Int) -> some View {
        if order == model.order {
            Text("\(order)")
                .font(UVVAFont.sans(15, .semibold))
                .foregroundStyle(LessonPalette.wine)
                .frame(width: 38, height: 38)
                .background(Circle().fill(LessonPalette.accent))
                .shadow(color: LessonPalette.accent.opacity(glows ? 0.9 : 0.35), radius: glows ? 14 : 6)
                .scaleEffect(glows ? 1.06 : 1)
        } else if order < model.order {
            Circle().fill(LessonPalette.ink.opacity(0.7)).frame(width: 10, height: 10)
        } else {
            Circle().strokeBorder(LessonPalette.ink.opacity(0.4), lineWidth: 1).frame(width: 10, height: 10)
        }
    }
}
