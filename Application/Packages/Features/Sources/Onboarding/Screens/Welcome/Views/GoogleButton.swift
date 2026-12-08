import DesignSystem
import SwiftUI

/// "Continue with Google": the outline pill under the Apple one (ONB-R29).
struct GoogleButton: View {
    var uiModel = GoogleButtonUIModel()
    var isEnabled: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(uiModel.logo, bundle: .module)
                    .resizable()
                    .frame(width: 16, height: 16)
                    .accessibilityHidden(true)
                Text(uiModel.continueWithGoogleText.uppercased())
                    .font(UVVAFont.sans(9.5, .semibold))
                    .tracking(2.85)
            }
            .foregroundStyle(UVVAColor.creamFill)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().strokeBorder(UVVAColor.creamFill.opacity(0.4), lineWidth: 0.75))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}
