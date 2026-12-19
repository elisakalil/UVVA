import SwiftUI

/// One dot per step, joined by a hairline: the steps passed filled, the current one glowing. The progress of a
/// lesson (LEARN-R13), of the Quiz readings (QUIZ-R07) and of the level on You › Progress.
public struct StepDots: View {
    /// How the current step stands out.
    public enum Current {
        /// Grape, the accent of the lesson's burgundy.
        case grape
        /// The ink itself, breathing softly: on the green pages, where grape is not the accent.
        case pulse
    }

    var current: Int
    var total: Int
    var ink: Color
    var style: Current
    var accessibilityLabel: String
    /// How far the current step is toward the next, 0...1: the line after the current dot fills that much.
    var fraction: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    public init(current: Int, total: Int, ink: Color, style: Current = .grape, fraction: Double = 0,
                accessibilityLabel: String) {
        self.fraction = min(max(fraction, 0), 1)
        self.current = current
        self.total = total
        self.ink = ink
        self.style = style
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<total, id: \.self) { index in
                dot(index)
                if index < total - 1 {
                    Rectangle()
                        .fill(ink.opacity(index < current ? 0.85 : 0.28))
                        .overlay(alignment: .leading) {
                            if index == current, fraction > 0 {
                                Rectangle().fill(ink.opacity(0.85))
                                    .scaleEffect(x: fraction, anchor: .leading)
                            }
                        }
                        .frame(minWidth: 4, maxWidth: .infinity)
                        .frame(height: 1)
                }
            }
        }
        .frame(height: 14)
        .animation(.spring(duration: 0.45, bounce: 0.2), value: current)
        .animation(.easeOut(duration: 0.6), value: fraction)
        .accessibilityElement()
        .accessibilityLabel(Text(accessibilityLabel))
    }

    @ViewBuilder private func dot(_ index: Int) -> some View {
        if index == current, style == .pulse {
            Circle().fill(ink).frame(width: 7, height: 7)
                .shadow(color: ink.opacity(breathing ? 0.7 : 0.15), radius: 4)
                .opacity(breathing ? 1 : 0.55)
                .onAppear {
                    guard !reduceMotion else { breathing = true; return }
                    withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { breathing = true }
                }
        } else if index == current {
            Circle().fill(UVVAColor.grape).frame(width: 7, height: 7)
                .shadow(color: UVVAColor.grape.opacity(0.75), radius: 4)
        } else if index < current {
            Circle().fill(ink).frame(width: 6, height: 6)
        } else {
            Circle().strokeBorder(ink.opacity(0.5), lineWidth: 1).frame(width: 6, height: 6)
        }
    }
}
