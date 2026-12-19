import Combine
import Core

@MainActor
protocol WelcomeViewModelProtocol: ObservableObject {
    var uiModel: WelcomeUIModel { get }
    func checkICloud() async
    func openLegal(_ tab: LegalTab)
    /// ONB-R31a.
    func toggleUsageData()
    func signIn(with provider: AuthProvider) async
}
