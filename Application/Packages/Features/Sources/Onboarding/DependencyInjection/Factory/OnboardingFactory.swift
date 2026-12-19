import Core
import Foundation

@MainActor
public struct OnboardingFactory: OnboardingFactoryProtocol {
    private let auth: any Authenticating
    private let profiles: any ProfileRepository
    private let maps: any PalateMapRepository
    private let social: any SocialService
    private let cloud: any CloudAccountStatus
    private let accountLookup: any AccountCloudLookup
    private let contacts: any ContactsProviding
    /// Where the invites sent from Contacts are kept (FRI-R04b).
    private let friends: (any FriendsRepository)?
    private let homeCountry: PhoneCountry
    /// ONB-R27b: how long the data of an account found in iCloud may take to reach the phone.
    private let restoreTimeout: Duration
    private let analytics: any Analytics
    /// ONB-R31a.
    private let consent: (any AnalyticsConsent)?

    public init(auth: any Authenticating, profiles: any ProfileRepository, maps: any PalateMapRepository,
                social: any SocialService, cloud: any CloudAccountStatus, accountLookup: any AccountCloudLookup,
                contacts: any ContactsProviding, friends: (any FriendsRepository)? = nil,
                homeCountry: PhoneCountry = PhoneCountries.defaultCountry(), restoreTimeout: Duration = .seconds(180),
                analytics: any Analytics = NoopAnalytics(), consent: (any AnalyticsConsent)? = nil) {
        self.analytics = analytics
        self.consent = consent
        self.auth = auth
        self.profiles = profiles
        self.maps = maps
        self.social = social
        self.cloud = cloud
        self.accountLookup = accountLookup
        self.contacts = contacts
        self.friends = friends
        self.homeCountry = homeCountry
        self.restoreTimeout = restoreTimeout
    }

    public func makeModule(onFinish: @escaping (OnboardingResult) -> Void) -> OnboardingModule {
        let draft = OnboardingDraft()
        let coordinator = OnboardingCoordinator(draft: draft, analytics: analytics, onFinish: onFinish)
        return OnboardingModule(
            draft: draft,
            coordinator: coordinator,
            welcome: makeWelcome(coordinator),
            name: NameViewModel(draft: draft, coordinator: coordinator),
            phone: PhoneViewModel(draft: draft, country: homeCountry,
                                  createAccountUseCase: CreateAccountUseCase(profiles: profiles, social: social),
                                  coordinator: coordinator),
            findFriends: FindFriendsViewModel(requestAccessUseCase: RequestContactsAccessUseCase(contacts: contacts),
                                              coordinator: coordinator),
            contacts: makeContacts(draft, coordinator)
        )
    }

    /// Contacts again, from the Friends tab (FRI-R06): the user's own account is the one that adds and invites.
    public func makeAddFriends(profile: Profile, onClose: @escaping () -> Void) -> AddFriendsModule {
        let draft = OnboardingDraft()
        draft.profile = profile
        let coordinator = AddFriendsCoordinator(onClose: onClose)
        let contacts = ContactsViewModel(draft: draft,
                                         findContactsUseCase: FindContactsOnUVVAUseCase(contacts: contacts, social: social,
                                                                                       homeCountry: homeCountry),
                                         sendRequestUseCase: SendFriendRequestUseCase(social: social),
                                         coordinator: coordinator,
                                         finishText: String(localized: "Done", bundle: .module),
                                         loadMap: { [maps] in try? await maps.currentMap() },
                                         invites: friends)
        return AddFriendsModule(contacts: contacts, coordinator: coordinator)
    }

    private func makeWelcome(_ coordinator: OnboardingCoordinator) -> WelcomeViewModel {
        WelcomeViewModel(cloud: cloud, signInUseCase: SignInUseCase(auth: auth),
                         findAccountUseCase: FindExistingAccountUseCase(profiles: profiles, maps: maps,
                                                                      cloud: accountLookup,
                                                                      restoreTimeout: restoreTimeout),
                         coordinator: coordinator, consent: consent ?? InMemoryAnalyticsConsent(),
                         analytics: analytics)
    }

    private func makeContacts(_ draft: OnboardingDraft, _ coordinator: OnboardingCoordinator) -> ContactsViewModel {
        ContactsViewModel(draft: draft,
                          findContactsUseCase: FindContactsOnUVVAUseCase(contacts: contacts, social: social,
                                                                        homeCountry: homeCountry),
                          sendRequestUseCase: SendFriendRequestUseCase(social: social), coordinator: coordinator,
                          invites: friends)
    }
}
