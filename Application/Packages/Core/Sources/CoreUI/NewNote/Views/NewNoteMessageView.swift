#if os(iOS)
import DesignSystem
import SwiftUI
import UIKit

/// "The camera is off" (CELLAR-R22): what went wrong, and two ways on. A reading that finds no wine has no page of
/// its own: the scanner says so (CELLAR-R21).
struct NewNoteMessageView: View {
    var model: NewNoteUIModel
    var onFillInByHand: () -> Void

    @Environment(\.openURL) private var openURL

    private var resources: NewNoteResourcesUIModel { model.resources }
    private var title: String { resources.deniedTitleText }
    private var message: String { resources.deniedBodyText }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 44)
            VStack(spacing: 40) {
                VStack(spacing: 0) {
                    Text(verbatim: "!")
                        .font(UVVAFont.sans(28, .ultraLight))
                        .frame(width: 52, height: 52)
                        .overlay { Circle().strokeBorder(UVVAColor.creamFill, lineWidth: 1) }
                        .accessibilityHidden(true)
                    Text(title)
                        .font(UVVAFont.sans(23, .ultraLight))
                        .tracking(-0.45)
                        .padding(.top, 18)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(UVVAFont.sans(12))
                        .lineSpacing(4)
                        .opacity(0.78)
                        .frame(maxWidth: 290)
                        .padding(.top, 8)
                }
                .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 30)
            Spacer(minLength: 24)
            VStack(spacing: 10) {
                NewNotePill(title: resources.openSettingsText, style: .filled,
                            ink: UVVAColor.creamFill, ground: UVVAColor.ink, action: primary)
                NewNotePill(title: resources.fillInByHandText, style: .outlined, ink: UVVAColor.creamFill,
                            ground: UVVAColor.ink, action: onFillInByHand)
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 20)
        }
        .foregroundStyle(UVVAColor.creamFill)
        .background(PageBackground(blur: 2, veiled: true).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    /// CELLAR-R22: "Open Settings" opens UVVA's page in the iOS Settings.
    private func primary() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}
#endif
