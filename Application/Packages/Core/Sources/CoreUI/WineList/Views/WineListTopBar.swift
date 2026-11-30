#if os(iOS)
import DesignSystem
import SwiftUI

/// The top of the list's screens: "Back" in a pill, when there is somewhere to go back to, and on the right a caption
/// ("8 WINES ON THE LIST") or "Close" in a pill, in ink on the parchment of the list's screens.
struct WineListTopBar: View {
    var caption: String
    var backText = ""
    var onBack: (() -> Void)?
    var closeText = ""
    var onClose: (() -> Void)?
    var ink = UVVAColor.mossDeep

    var body: some View {
        HStack(alignment: .center) {
            if let onBack {
                BackPillButton(title: backText, tint: ink, action: onBack)
            }
            Spacer(minLength: 12)
            if let onClose {
                Button(action: onClose) {
                    PillLabel(text: closeText, tint: ink)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(closeText))
            }
            Text(caption.uppercased())
                .font(UVVAFont.sans(9.5))
                .tracking(1.9)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(ink.opacity(0.62))
        }
        .foregroundStyle(ink)
    }
}
#endif
