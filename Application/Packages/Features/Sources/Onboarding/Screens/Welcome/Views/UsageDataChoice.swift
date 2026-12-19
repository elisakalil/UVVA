import DesignSystem
import SwiftUI

/// ONB-R31a: "Share anonymous usage data to help improve UVVA", under the agreement, in its type. Off until ticked.
struct UsageDataChoice: View {
    let text: String
    let isOn: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 12))
                    .foregroundStyle(UVVAColor.creamFill.opacity(isOn ? 0.9 : 0.55))
                Text(text)
                    .font(UVVAFont.sans(11))
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(UVVAColor.creamFill.opacity(0.55))
            }
            .frame(maxWidth: 300)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}
