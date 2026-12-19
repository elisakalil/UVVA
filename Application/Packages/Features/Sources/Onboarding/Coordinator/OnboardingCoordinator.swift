import Core
import Observation

/// Applies valid transitions; the application decides what follows onboarding.
@MainActor @Observable
final class OnboardingCoordinator: OnboardingCoordinatorProtocol {
    private(set) var flow = OnboardingFlow() {
        didSet { if flow.step != oldValue.step { trackStep() } }
    }
    private let draft: OnboardingDraft
    private let onFinish: (OnboardingResult) -> Void
    @ObservationIgnored private let analytics: any Analytics

    init(draft: OnboardingDraft, analytics: any Analytics = NoopAnalytics(),
         onFinish: @escaping (OnboardingResult) -> Void) {
        self.draft = draft
        self.analytics = analytics
        self.onFinish = onFinish
        trackStep()
    }

    /// The onboarding funnel (PLANO-ANALYTICS §6.2): each screen once it is shown.
    private func trackStep() {
        let step: AnalyticsEvent.OnboardingStep? = switch flow.step {
        case .welcome: .welcome
        case .legal: .legal
        case .name: .name
        case .phone: .phone
        case .findFriends: .findFriends
        case .contacts: .contacts
        case .lookingUpAccount, .done: nil
        }
        if let step { analytics.track(.onboardingStepViewed(step)) }
    }

    var step: OnboardingStep { flow.step }
    var screen: OnboardingStep { flow.screen }

    func back() {
        if step == .name { draft.identity = nil }
        flow.back()
    }

    func openLegal(_ tab: LegalTab) { flow.openLegal(tab) }

    func signedIn(_ identity: AuthIdentity) {
        guard step == .welcome else { return }
        draft.identity = identity
        flow.signedIn()
    }

    func accountLookedUp(_ account: ExistingOnboardingAccount?) {
        guard step == .lookingUpAccount else { return }
        flow.accountLookedUp(exists: account != nil)
        if let account {
            onFinish(.existingAccount(account.profile, hasMap: account.hasMap))
        } else {
            draft.name = draft.identity?.givenName ?? ""
        }
    }

    /// ONB-R27b: the sign-in is asked again from the Welcome.
    func accountLookUpFailed() {
        guard step == .lookingUpAccount else { return }
        draft.identity = nil
        flow.lookUpFailed()
    }

    func continueFromName() {
        guard step == .name else { return }
        flow.next()
    }

    func accountCreated(_ profile: Profile) {
        guard step == .phone else { return }
        draft.profile = profile
        analytics.track(.phoneSaved())
        flow.next()
    }

    func contactsAnswered(granted: Bool) {
        guard step == .findFriends else { return }
        analytics.track(.contactsAnswered(granted: granted))
        flow.contactsAnswered(granted: granted)
        if step == .done { finishNewAccount() }
    }

    func finishContacts() {
        guard step == .contacts else { return }
        flow.next()
        finishNewAccount()
    }

    private func finishNewAccount() {
        guard let profile = draft.profile else { return }
        onFinish(.newAccount(profile))
    }
}
