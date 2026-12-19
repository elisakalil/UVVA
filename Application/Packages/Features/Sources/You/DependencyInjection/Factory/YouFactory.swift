import Core
import Foundation

@MainActor
public struct YouFactory: YouFactoryProtocol {
    private let profiles: any ProfileRepository
    private let maps: any PalateMapRepository
    private let catalog: any CatalogRepository
    private let courses: any CourseCatalog
    private let learning: any LearningRepository
    private let social: any SocialService
    private let reminders: any ReminderRepository
    private let scheduler: any ReminderScheduling
    private let cellar: any CellarRepository
    /// FRI-R15b: where the tables kept with "Save for later" are.
    private let friends: (any FriendsRepository)?
    /// YOU-R22a: "Share usage data".
    private let consent: (any AnalyticsConsent)?
    private let analytics: any Analytics

    public init(profiles: any ProfileRepository, maps: any PalateMapRepository, catalog: any CatalogRepository,
                courses: any CourseCatalog, learning: any LearningRepository, social: any SocialService,
                reminders: any ReminderRepository, scheduler: any ReminderScheduling, cellar: any CellarRepository,
                friends: (any FriendsRepository)? = nil, consent: (any AnalyticsConsent)? = nil,
                analytics: any Analytics = NoopAnalytics()) {
        self.consent = consent
        self.analytics = analytics
        self.profiles = profiles
        self.maps = maps
        self.catalog = catalog
        self.courses = courses
        self.learning = learning
        self.social = social
        self.reminders = reminders
        self.scheduler = scheduler
        self.cellar = cellar
        self.friends = friends
    }

    public func makeViewModel(coordinator: any YouCoordinatorProtocol) -> YouViewModel {
        YouViewModel(
            loadYouUseCase: LoadYouUseCase(profiles: profiles, maps: maps, catalog: catalog, courses: courses,
                                          learning: learning, reminders: reminders, cellar: cellar,
                                          friends: friends),
            makeScreens: { owner in
                let readModel = { [weak owner] in owner?.contentModel ?? YouContentModel() }
                return (
                    ProgressViewModel(readModel: readModel, coordinator: coordinator),
                    MapViewModel(content: readModel(), coordinator: coordinator),
                    makeSettings(owner: owner, coordinator: coordinator)
                )
            }
        )
    }

    private func makeSettings(owner: YouViewModel, coordinator: any YouCoordinatorProtocol) -> SettingsViewModel {
        let saveProfile = SaveProfileUseCase(profiles: profiles, social: social, cellar: cellar)
        let readModel = { [weak owner] in owner?.contentModel ?? YouContentModel() }
        let onProfileSaved: (Profile) -> Void = { [weak owner] in owner?.profileSaved($0) }
        return SettingsViewModel(
            readModel: readModel, onProfileSaved: onProfileSaved, coordinator: coordinator,
            setMapPublicUseCase: SetMapPublicUseCase(saveProfile: saveProfile),
            signOutUseCase: SignOutUseCase(scheduler: scheduler),
            deleteAccountUseCase: DeleteAccountUseCase(social: social, profiles: profiles, scheduler: scheduler),
            editName: EditNameViewModel(readModel: readModel, onProfileSaved: onProfileSaved,
                                         saveNameUseCase: SaveNameUseCase(saveProfile: saveProfile)),
            editHandle: EditHandleViewModel(readModel: readModel, onProfileSaved: onProfileSaved,
                                             saveHandleUseCase: SaveHandleUseCase(
                                                registry: HandleRegistry(social: social, profiles: profiles),
                                                profiles: profiles, saveProfile: saveProfile)),
            editPhone: EditPhoneViewModel(readModel: readModel, onProfileSaved: onProfileSaved,
                                           savePhoneUseCase: SavePhoneUseCase(saveProfile: saveProfile, social: social)),
            editPhoto: EditPhotoViewModel(readModel: readModel, onProfileSaved: onProfileSaved,
                                           savePhotoUseCase: SavePhotoUseCase(saveProfile: saveProfile)),
            reminder: ReminderViewModel(readModel: readModel,
                                          onReminderSaved: { [weak owner, analytics] reminder in
                                              analytics.track(reminder.map { .reminderSaved(weekdays: $0.weekdays.count) }
                                                              ?? .reminderTurnedOff())
                                              analytics.set(.reminderOn(reminder != nil))
                                              owner?.reminderSaved(reminder)
                                          },
                                          saveReminderUseCase: SaveReminderUseCase(reminders: reminders, scheduler: scheduler)),
            certificates: CertificatesViewModel(readModel: readModel, coordinator: coordinator),
            tables: TablesViewModel(readModel: readModel, coordinator: coordinator),
            consent: consent ?? InMemoryAnalyticsConsent()
        )
    }
}
