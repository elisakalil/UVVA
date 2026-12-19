import DesignSystem
import SwiftUI

/// The lesson's progress: a thick bar that fills in grape, with a bright line on top, and springs forward each step.
struct LessonProgressBar: View {
    var current: Int
    var total: Int
    var ink: Color
    var accessibilityLabel: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Steps done, counting the one on screen as half done, so the first step already shows a sliver.
    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return min(1, (CGFloat(current) + 0.5) / CGFloat(total))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                // The empty track is clear, only a hairline, so the grape fill is the one thing that reads.
                Capsule().strokeBorder(ink.opacity(0.28), lineWidth: 1)
                Capsule()
                    .fill(UVVAColor.grape)
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(.white.opacity(0.32))
                            .frame(height: 2.5)
                            .padding(.horizontal, 6)
                            .padding(.top, 2.5)
                    }
                    .frame(width: max(10, proxy.size.width * fraction))
                    .shadow(color: UVVAColor.grape.opacity(0.6), radius: 6)
            }
        }
        .frame(height: 10)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.55, bounce: 0.35), value: current)
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityLabel))
    }
}
