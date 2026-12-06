import DesignSystem
import SwiftUI

/// After the sign-in, while the account is looked up (ONB-R27). Says why it waits once iCloud has the account and
/// its data is coming to the phone (ONB-R27b).
struct LookingUpAccountView<ViewModel: WelcomeViewModelProtocol>: View {
    @ObservedObject var viewModel: ViewModel

    var body: some View {
        VStack(spacing: 24) {
            GrapeLoop().frame(width: 100, height: 140)
            if viewModel.uiModel.isRestoring {
                Text(viewModel.uiModel.restoringText)
                    .font(UVVAFont.sans(14))
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 260)
                    .opacity(0.8)
                    .transition(.opacity)
            }
        }
        .animation(.smooth, value: viewModel.uiModel.isRestoring)
    }
}
