import Core
import Foundation
import Combine

@MainActor
final class WelcomeViewModel: WelcomeViewModelProtocol {
    @Published private(set) var uiModel = WelcomeUIModel()

    private let cloud: any CloudAccountStatus
    private let signInUseCase: any SignInUseCaseProtocol
    private let findAccountUseCase: any FindExistingAccountUseCaseProtocol
    private weak var coordinator: (any OnboardingCoordinatorProtocol)?
    private let consent: any AnalyticsConsent
    private let analytics: any Analytics

    init(cloud: any CloudAccountStatus, signInUseCase: any SignInUseCaseProtocol,
         findAccountUseCase: any FindExistingAccountUseCaseProtocol,
         coordinator: any OnboardingCoordinatorProtocol,
         consent: any AnalyticsConsent = InMemoryAnalyticsConsent(), analytics: any Analytics = NoopAnalytics()) {
        self.consent = consent
        self.analytics = analytics
        self.cloud = cloud
        self.signInUseCase = signInUseCase
        self.findAccountUseCase = findAccountUseCase
        self.coordinator = coordinator
        uiModel.sharesUsageData = consent.sharesUsageData
    }

    func checkICloud() async { uiModel.iCloudAvailable = await cloud.isAvailable() }

    func openLegal(_ tab: LegalTab) { coordinator?.openLegal(tab) }

    func toggleUsageData() {
        consent.setSharesUsageData(!consent.sharesUsageData)
        uiModel.sharesUsageData = consent.sharesUsageData
    }

    func signIn(with provider: AuthProvider) async {
        guard uiModel.iCloudAvailable == true, !uiModel.isSigningIn else { return }
        uiModel.isSigningIn = true
        uiModel.notice = nil
        defer { uiModel.isSigningIn = false }
        do {
            guard let identity = try await signInUseCase.execute(with: provider) else { return }
            coordinator?.signedIn(identity)
            let lookUp = await findAccountUseCase.execute(login: identity.login) { uiModel.isRestoring = true }
            uiModel.isRestoring = false
            switch lookUp {
            case let .found(account):
                coordinator?.accountLookedUp(account)
            case .notFound:
                coordinator?.accountLookedUp(nil)
            case .unreachable:
                uiModel.notice = uiModel.iCloudUnreachableText
                coordinator?.accountLookUpFailed()
            case .stillArriving:
                uiModel.notice = uiModel.stillArrivingText
                coordinator?.accountLookUpFailed()
            }
        } catch {
            analytics.track(.loginFailed(provider))
            uiModel.notice = provider == .google ? uiModel.googleUnreachableText : uiModel.appleUnreachableText
        }
    }
}
