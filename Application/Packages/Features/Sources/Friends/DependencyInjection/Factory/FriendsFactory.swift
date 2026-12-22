import Core
import CoreUI
import Foundation

/// Composition root for Friends. The app injects the repositories and services.
@MainActor
public struct FriendsFactory: FriendsFactoryProtocol {
    private let profiles: any ProfileRepository
    private let maps: any PalateMapRepository
    private let friends: any FriendsRepository
    private let catalog: any CatalogRepository
    private let social: any SocialService
    private let contacts: any ContactsProviding
    /// Which wines the Cellar holds, for the wine sheet of a friend's Map (FRI-R11).
    private let cellar: (any CellarRepository)?
    /// FRI-R11b, R11c: sending wines to friends, and the catalog the wines received are read from.
    private let sharing: (any WineSharingService)?
    private let wines: (any WineLookup)?
    /// FRI-R12a: the app's label scanner, which hands over the wine it reads.
    private let makeWineScan: ((@escaping (Wine) -> Void) -> NewNoteViewModel)?
    /// FRI-R15a: the model on the phone, which says why each wine of a table goes with its dish.
    private let explainer: (any PairingExplaining)?
    private let homeCountry: PhoneCountry
    private let now: () -> Date
    private let analytics: any Analytics

    public init(profiles: any ProfileRepository, maps: any PalateMapRepository, friends: any FriendsRepository,
                catalog: any CatalogRepository,
                social: any SocialService, contacts: any ContactsProviding, cellar: (any CellarRepository)? = nil,
                sharing: (any WineSharingService)? = nil, wines: (any WineLookup)? = nil,
                makeWineScan: ((@escaping (Wine) -> Void) -> NewNoteViewModel)? = nil,
                explainer: (any PairingExplaining)? = nil,
                homeCountry: PhoneCountry = PhoneCountries.defaultCountry(), now: @escaping () -> Date = Date.init,
                analytics: any Analytics = NoopAnalytics()) {
        self.analytics = analytics
        self.profiles = profiles
        self.maps = maps
        self.friends = friends
        self.catalog = catalog
        self.social = social
        self.contacts = contacts
        self.cellar = cellar
        self.sharing = sharing
        self.wines = wines
        self.makeWineScan = makeWineScan
        self.explainer = explainer
        self.homeCountry = homeCountry
        self.now = now
    }

    /// The tab. `onFriendsChange` lets the app refresh the Home's friends card (HOME-R11); `onAddToCellar` opens the
    /// Cellar's new note for a wine a friend sent (FRI-R11c) or one read for the user and the friend(s);
    /// `onHasFriends` lets the app ask for pushes.
    public func makeViewModel(onFriendsChange: @escaping () -> Void = {},
                              onAddFriends: @escaping () -> Void = {},
                              onAddToCellar: @escaping (Wine) -> Void = { _ in },
                              onHasFriends: @escaping () -> Void = {},
                              onBackToHome: @escaping () -> Void = {}) -> FriendsViewModel {
        let cellarWines = CellarWinesUseCase(cellar: cellar)
        let shareWine = TrackedShareWine(base: ShareWineUseCase(sharing: sharing, wines: wines), analytics: analytics)
        let buildTable = TrackedBuildTable(base: BuildTableUseCase(catalog: catalog, now: now), analytics: analytics)
        let lastTable = LastTableUseCase(friends: friends)
        let savedTables = TrackedSavedTables(base: SavedTablesUseCase(friends: friends), analytics: analytics)
        let remove = RemoveFriendUseCase(social: social, friends: friends)
        let pinnedFriend = PinnedFriendUseCase(friends: friends)
        return FriendsViewModel(
            loadUser: LoadUserUseCase(profiles: profiles, maps: maps),
            refreshFriends: RefreshFriendsUseCase(social: social, friends: friends),
            findQuickAdd: FindQuickAddUseCase(contacts: contacts, social: social, friends: friends, homeCountry: homeCountry),
            sendRequest: SendFriendRequestUseCase(social: social),
            declineRequest: DeclineRequestUseCase(friends: friends),
            dismiss: DismissSuggestionUseCase(friends: friends),
            cancel: CancelRequestUseCase(social: social),
            contacts: ContactsAccessUseCase(contacts: contacts),
            lastTable: lastTable,
            shareWine: shareWine,
            cellarWines: cellarWines,
            pendingInvites: PendingInvitesUseCase(friends: friends, social: social, homeCountry: homeCountry),
            savedTables: savedTables,
            findByHandle: FindByHandleUseCase(social: social),
            makeProfile: { friend, user, setsTable, owner in
                FriendProfileViewModel(friend: friend, user: user, setsTable: setsTable, buildTable: buildTable,
                                       explainer: explainer, savedTables: savedTables,
                                       lastTable: lastTable, removeFriend: remove, shareWine: shareWine,
                                       makeWineScan: makeWineScan,
                                       allFriends: { [weak owner] in owner?.allFriends ?? [] },
                                       cellarWines: cellarWines,
                                       // FRI-R10a: the Home's match card follows the pin.
                                       pinnedFriend: pinnedFriend, onPinChange: onFriendsChange,
                                       onAddToCellar: onAddToCellar,
                                       onRemoved: { [weak owner] id in owner?.friendRemoved(id) },
                                       onClose: { [weak owner] in owner?.closeFriend() })
            },
            makeGroupTable: { members, user, owner in
                GroupTableViewModel(friends: members, user: user, buildTable: buildTable, explainer: explainer,
                                    savedTables: savedTables,
                                    lastTable: lastTable,
                                    shareWine: shareWine, makeWineScan: makeWineScan,
                                    allFriends: { [weak owner] in owner?.allFriends ?? [] },
                                    cellarWines: cellarWines,
                                    onAddToCellar: onAddToCellar,
                                    onClose: { [weak owner] in owner?.closeGroupTable() })
            },
            now: now,
            onFriendsChange: onFriendsChange,
            onAddFriends: onAddFriends,
            onAddToCellar: onAddToCellar,
            onHasFriends: onHasFriends,
            onBackToHome: onBackToHome,
            analytics: analytics)
    }
}
