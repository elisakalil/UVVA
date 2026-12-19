import DesignSystem
import SwiftUI
import UIKit

/// LEARN-R19, as a celebration felt in the hand, always good news. In order: the toast pops in as two glasses touch;
/// the XP counts up with a tick for each number and lands with a success and a burst of grapes; the module bar fills
/// to this lesson and ends in a shower of sparks. Then, after a breath, it calls `onCelebrated` and the player moves on by itself. Answers are never
/// counted here.
struct SummaryStepView: View {
    var resources = LearnResourcesUIModel()
    var model: LessonSummaryUIModel
    var onCelebrated: () -> Void = {}

    @State private var showsToast = false
    @State private var showsXP = false
    @State private var shownXP = 0
    @State private var burst = false
    @State private var moduleFill: CGFloat = 0
    @State private var showsModule = false
    /// The last beat: a small, quick burst where the module bar stops.
    @State private var finale = false
    @State private var clink = ToastClink()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Text(model.toast)
                .font(UVVAFont.redGrapes(60))
                .foregroundStyle(LessonPalette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .lessonPop(showsToast)
            Text(model.toastMeaning.uppercased())
                .font(UVVAFont.sans(10))
                .tracking(2.4)
                .foregroundStyle(LessonPalette.dim)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
                .lessonRise(showsToast, delay: 0.15)

            ZStack {
                VStack(spacing: 2) {
                    Text("+\(shownXP)")
                        .font(UVVAFont.sans(76, .ultraLight))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(shownXP)))
                    Text(resources.xpText.uppercased())
                        .font(UVVAFont.sans(11, .medium))
                        .tracking(3)
                        .foregroundStyle(LessonPalette.accent)
                }
                .scaleEffect(burst && !reduceMotion ? 1.06 : 1)
                .animation(.spring(duration: 0.4, bounce: 0.6), value: burst)
            }
            .frame(height: 150)
            // The grains fly over the rest of the page, so the XP is drawn above it.
            .overlay { NeonBurst(isOn: burst) }
            .zIndex(1)
            .padding(.top, 36)
            .lessonRise(showsXP)

            moduleCard
                .padding(.top, 36)
                .lessonRise(showsModule)
        }
        .foregroundStyle(LessonPalette.ink)
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .frame(maxWidth: .infinity)
        .task { await celebrate() }
    }

    /// The module's bar, filling from the lessons before to this one.
    private var moduleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.moduleProgress.uppercased())
                .font(UVVAFont.sans(10, .medium))
                .tracking(2.4)
                .foregroundStyle(LessonPalette.dim)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().strokeBorder(LessonPalette.ink.opacity(0.28), lineWidth: 1)
                    Capsule()
                        .fill(LessonPalette.accent)
                        .frame(width: max(10, proxy.size.width * moduleFill))
                        .shadow(color: LessonPalette.accent.opacity(0.6), radius: 6)
                }
                .overlay(alignment: .leading) {
                    NeonBurst(isOn: finale, reach: 0.32, pace: 0.45, count: 44, sparks: true)
                        .frame(width: 0, height: 0)
                        .offset(x: proxy.size.width * moduleFill - 4)
                }
            }
            .frame(height: 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func celebrate() async {
        let total = CGFloat(max(1, model.total))
        moduleFill = CGFloat(model.order - 1) / total
        guard !reduceMotion, !UIAccessibility.isVoiceOverRunning else {
            showsToast = true; showsXP = true; showsModule = true
            shownXP = model.xp
            moduleFill = CGFloat(model.order) / total
            // VoiceOver users move on with the button, at their own pace.
            if !UIAccessibility.isVoiceOverRunning {
                try? await Task.sleep(for: .seconds(2.5))
                if !Task.isCancelled { onCelebrated() }
            }
            return
        }
        let tick = UIImpactFeedbackGenerator(style: .light)
        let thud = UIImpactFeedbackGenerator(style: .medium)
        tick.prepare()
        do {
            // The toast, and the glasses touch.
            try await Task.sleep(for: .milliseconds(150))
            showsToast = true
            try await Task.sleep(for: .milliseconds(250))
            clink.play()

            // The XP counts up, a tick for each step, and lands.
            try await Task.sleep(for: .milliseconds(500))
            showsXP = true
            try await Task.sleep(for: .milliseconds(250))
            let steps = min(model.xp, 15)
            for step in 1...max(1, steps) {
                withAnimation(.snappy(duration: 0.08)) { shownXP = model.xp * step / max(1, steps) }
                tick.impactOccurred(intensity: 0.35 + 0.5 * CGFloat(step) / CGFloat(max(1, steps)))
                try await Task.sleep(for: .milliseconds(55))
            }
            burst = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)

            // The module bar fills to this lesson.
            try await Task.sleep(for: .milliseconds(650))
            showsModule = true
            try await Task.sleep(for: .milliseconds(250))
            withAnimation(.spring(duration: 0.8, bounce: 0.3)) { moduleFill = CGFloat(model.order) / total }
            try await Task.sleep(for: .milliseconds(450))
            thud.impactOccurred(intensity: 0.7)
            finale = true
            try await Task.sleep(for: .milliseconds(90))
            tick.impactOccurred(intensity: 0.9)

            // A breath to take it in, then on.
            try await Task.sleep(for: .seconds(1.4))
            onCelebrated()
        } catch {
            return
        }
    }
}
