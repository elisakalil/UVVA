import DesignSystem
import SwiftUI

/// The pill at the foot of the player: the label on the left and an arrow on the right.
/// Filled cream on wine, wine on the tip, the answer's colour after "Check"; a faint ring while it cannot be used yet.
struct LessonButton: View {
    enum Style: Equatable { case filled, onTip, tinted(Color) }

    var title: String
    var style: Style = .filled
    var isEnabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title.uppercased())
                Spacer()
                Text(verbatim: "→")
            }
            .font(UVVAFont.sans(11, .regular))
            .tracking(2.4)
            .foregroundStyle(foreground)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                switch (style, isEnabled) {
                case (.filled, true): Capsule().fill(LessonPalette.ink)
                case (.onTip, true): Capsule().fill(LessonPalette.wine)
                case let (.tinted(color), true): Capsule().fill(color)
                case (_, false): Capsule().strokeBorder(LessonPalette.ink.opacity(DisabledPill.ringOpacity), lineWidth: 1)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(LessonPressStyle())
        .disabled(!isEnabled)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: isEnabled)
    }

    private var foreground: Color {
        guard isEnabled else { return LessonPalette.ink.opacity(DisabledPill.textOpacity) }
        return switch style {
        case .filled, .tinted: LessonPalette.wine
        case .onTip: LessonPalette.ink
        }
    }
}
