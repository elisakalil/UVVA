import Cellar
import CoreUI
import Core
import DesignSystem
import Friends
import SwiftUI
import Home
import Learn
import Onboarding
import OSLog
import Quizz
import Storage
import You

@MainActor @Observable
final class AppCoordinator {
    private(set) var route: AppRoute = .launching
    private(set) var onboarding: OnboardingModule?
    private(set) var quiz: QuizViewModel?
    private(set) var home: HomeViewModel?
    private(set) var tour: GuidedTourViewModel?
    private(set) var you: YouViewModel?
    private(set) var learn: LearnViewModel?
    private(set) var cellarTab: CellarViewModel?
    private(set) var friends: FriendsViewModel?
    /// FRI-R06: the Onboarding's contacts list, opened over the Friends tab.
    private(set) var addFriends: AddFriendsModule?
    /// The originating feature presents the note (CELLAR-R14).
    private(set) var newNote: (origin: AppTab, model: NewNoteViewModel)?
    /// WINELIST-R01: the Home's scan reads a label or a restaurant's wine list; the list's side of the sheet.
    private(set) var wineList: WineListViewModel?
    private(set) var profile: Profile?
    private var isOpeningCourse = false
    /// A lesson opened from a Home card stays over the Home: dismissing it returns there, not to Learn.
    private var courseOpensOverHome = false
    private var navigationTask: Task<Void, Never>?
    private var prefetchTask: Task<Void, Never>?
    /// The tabs are loading under the Splash: a change of friends is read with the Home there, not after.
    private var isLoadingTabs = false
    private var friendsChangedWhileLoading = false
    /// The user has friends, found under the Splash: notifications are asked for once it has faded out.
    private var pushesAwaitReveal = false
    
    var launchError: String?
    var selectedTab: AppTab = .home
    /// The tabs are drawn under the Splash, before they are shown, so each one is built while the Splash waits
    /// instead of on its first tap (`warmTabs()`).
    private(set) var mountsTabs = false
    /// The tabs are being built one after the other under the Splash: a tab chosen now was not chosen by the user.
    private(set) var isWarmingTabs = false
    /// The root view can draw the tabs under the Splash: its fonts and the glass are ready, and the Splash covers the
    /// whole screen. Off again on every trip back to the Splash, which fades in over the screen it leaves (the Quiz):
    /// a tab drawn while it fades in shows through it.
    private var canBuildTabs = false

    private let maps: PalateMapStore
    private let questions: QuizQuestionStore
    private let profiles: ProfileStore
    private let catalog: CatalogStore
    private let courses: CatalogStore
    private let reminders: ReminderStore
    private let cellar: CellarStore
    private let learning: LearningStore
    private let friendsStore: FriendsStore
    private let notifications: NotificationStore
    private let scheduler = LocalReminderScheduler()
    private let auth: any Authenticating
    private let cloud: any CloudAccountStatus
    private let accountLookup: any AccountCloudLookup
    private let social: any SocialService
    private let catalogSync: CatalogSync
    private let logger = Logger(subsystem: "app.uvva", category: "app")
    private let content: ContentLoader

    static let minimumSplash = Duration.milliseconds(1260)
    /// The longest the Splash waits for what depends on the network (friends, the day's catalog changes, the
    /// contributions); past it they finish behind the tabs. What is read from the phone is always waited for.
    static let networkWaitLimit = Duration.seconds(8)
    static let signedOutKey = "session.signedOut"

    init(stores: AppStores, content: ContentLoader) {
        self.content = content

        maps = stores.maps
        questions = stores.questions
        profiles = stores.profiles
        catalog = stores.catalog
        courses = stores.courses
        reminders = stores.reminders
        cellar = stores.cellar
        learning = stores.learning
        friendsStore = stores.friends
        notifications = stores.notifications

        auth = AccountAuth()
        cloud = ICloudAccountStatus()
        accountLookup = CloudKitAccountLookup()
        social = stores.social
        catalogSync = stores.catalogSync
    }
    
    func start() async throws {
        guard route == .launching else { return }

        // An iCloud holds one UVVA account: accounts made before that rule, or on two devices before they
        // synced, become one before it is read.
        await mergeDuplicateAccounts()
        var current = try await profiles.currentProfile()

        if UserDefaults.standard.bool(forKey: Self.signedOutKey) {
            current = nil
        } else if let saved = current, !(await isStillAuthorized(saved)) {
            current = nil
        }

        let hasMap: Bool
        if current == nil {
            hasMap = false
        } else {
            hasMap = try await maps.currentMap() != nil
        }

        try Task.checkCancellation()
        profile = current

        switch LaunchRoute.resolve(profile: current, hasMap: hasMap) {
        case .welcome:
            openOnboarding()

        case .quiz:
            try await prepareQuiz(.firstMap)

        case .home:
            let tourPending = !(
                current?.seenTours.contains(GuidedTour.tourID) ?? true
            )
            try await prepareTabs(
                after: tourPending ? .homeWithTour : nil
            )
        }
    }

    /// The session stays open while any login connected to the account still is.
    private func isStillAuthorized(_ profile: Profile) async -> Bool {
        for login in profile.logins {
            if await auth.isStillAuthorized(login.userID, provider: login.provider) { return true }
        }
        return false
    }

    /// Joins the accounts of this iCloud into the oldest (`ProfileStore.mergeDuplicateAccounts`). The public side
    /// of each one removed goes too: its public profile, handles and requests, then the phone's contact key is
    /// published again for the account that stays, since the removed one may have held it and `publishContactKey`
    /// does not take a key from another account. Offline, that part is only logged.
    @discardableResult
    private func mergeDuplicateAccounts() async -> Profile? {
        let merged: (kept: Profile, removed: [Profile])?
        do {
            merged = try await profiles.mergeDuplicateAccounts()
        } catch {
            logger.error("Accounts not merged: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        guard let merged else { return nil }
        logger.info("Merged \(merged.removed.count) duplicate account(s) into the oldest")
        let social = social
        let logger = logger
        let kept = merged.kept
        for removed in merged.removed {
            Task.detached(priority: .utility) {
                do {
                    try await social.deleteAccount(userID: removed.id, phone: removed.phone)
                    if let phone = kept.phone {
                        _ = try await social.publishContactKey(phone: phone, userID: kept.id)
                    }
                } catch {
                    logger.info("Merged account not cleaned up: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
        return kept
    }

    private func openOnboarding() {
        onboarding = OnboardingFactory(auth: auth, profiles: profiles, maps: maps, social: social, cloud: cloud,
                                       accountLookup: accountLookup, contacts: DeviceContacts(),
                                       friends: friendsStore).makeModule { [weak self] result in
            self?.finishOnboarding(result)
        }
        route = .onboarding
    }

    private func finishOnboarding(_ result: OnboardingResult) {
        UserDefaults.standard.removeObject(forKey: Self.signedOutKey)
        // Two devices may each have made an account before syncing; the oldest stays.
        Task {
            guard let kept = await mergeDuplicateAccounts(), kept.id != profile?.id else { return }
            profile = kept
        }
        switch result {
        case let .newAccount(profile):
            self.profile = profile
            openFirstQuiz()
        case let .existingAccount(profile, hasMap):
            self.profile = profile
            restoreReminder()
            if hasMap { openTabs(after: nil) } else { openQuiz(.firstMap) }
        }
    }

    func openQuiz(_ entry: QuizEntry) {
        navigate {
            try await self.prepareQuiz(entry)
        }
    }

    /// After the contacts (or "not now" on Find friends), the Onboarding fades straight into the Quiz: its questions
    /// came in long before, under the first Splash, so there is nothing to hide behind a second one. Only if they
    /// have not, the Splash covers the wait.
    private func openFirstQuiz() {
        guard content.questionsAreReady else { return openQuiz(.firstMap) }
        guard navigationTask == nil else { return }
        navigationTask = Task {
            defer { navigationTask = nil }
            do {
                try await prepareQuiz(.firstMap)
            } catch is CancellationError {
                return
            } catch {
                launchError = error.localizedDescription
            }
        }
    }

    private func prepareQuiz(_ entry: QuizEntry) async throws {
        try await content.waitForQuestions()

        let model = QuizFactory(questions: questions, maps: maps, catalog: catalog).makeViewModel(
            entry: entry, firstName: profile?.firstName,
            coordinator: QuizCoordinator(entry: entry) { [weak self] exit in
                self?.finishQuiz(exit)
            }
        )

        try await model.prepare()
        try Task.checkCancellation()

        quiz = model
        onboarding = nil
        route = .quiz(entry)
    }

    private func finishQuiz(_ exit: QuizExit) {
        publishPublicProfile()
        openTabs(after: exit)
    }

    private func openTabs(after quizExit: QuizExit?) {
        navigate {
            try await self.prepareTabs(after: quizExit)
        }
    }

    private func prepareTabs(after quizExit: QuizExit?) async throws {
        try await content.waitUntilReady()

        if quizExit == .youMap { home = nil }
        home = home ?? HomeFactory(
            profiles: profiles,
            maps: maps,
            catalog: catalog,
            cellar: cellar,
            courses: courses,
            learning: learning,
            friends: friendsStore,
            notifications: notifications,
            social: social,
            sharing: social as? any WineSharingService
        ).makeViewModel(coordinator: HomeCoordinator(
            onOpenCourse: { [weak self] id in
                self?.openCourse(id, overHome: true)
            },
            onOpenLearn: { [weak self] kind in
                self?.openLearn(kind)
            },
            onOpenLesson: { [weak self] suggestion in
                self?.openCourse(suggestion.courseID, lessonID: suggestion.lessonID, overHome: true)
            },
            onScan: { [weak self] in self?.openNewNote(from: .home, readsWineList: true) },
            onOpenCellarNote: { [weak self] wine, ratedVerdict in
                self?.openNewNote(from: .home, for: wine, ratedVerdict: ratedVerdict)
            },
            onOpenCellarEntry: { [weak self] wineKey in self?.openCellarNote(wineKey) },
            onOpenFriends: { [weak self] in self?.openFriendsSelection() },
            onOpenFriendMatch: { [weak self] id in self?.openFriendMatch(id) },
            onOpenFriend: { [weak self] id in self?.openFriendProfile(id) },
            onOpenMapHistory: { [weak self] in self?.openMapHistory() },
            onOpenFriendRequests: { [weak self] in self?.openFriendRequests() },
            onOpenReceivedWine: { [weak self] id in self?.openSharedWine(id) },
            onWineAddedToCellar: { [weak self] wineKey in self?.cellarTab?.refreshEntry(wineKey) }
        ))

        you = you ?? makeYou()

        cellarTab = cellarTab ?? cellarFactory.makeViewModel(
            onAdd: { [weak self] in self?.openNewNote(from: .cellar) },
            onNoteChange: { [weak self] in self?.noteChanged() },
            // CELLAR-R27: Edit on a saved note opens it in the new note.
            onEditNote: { [weak self] entry, wine in self?.openNewNote(from: .cellar, for: wine, editing: entry) })

        friends = friends ?? FriendsFactory(profiles: profiles, maps: maps, friends: friendsStore, catalog: catalog,
                                            social: social, contacts: DeviceContacts(), cellar: cellar,
                                            sharing: social as? any WineSharingService, wines: catalog,
                                            makeWineScan: { [cellar, maps, catalog] onScanned in
                                                // FRI-R12a: the new note's camera and reading, scan only.
                                                Self.makeWineScan(cellar: cellar, maps: maps, catalog: catalog,
                                                                  onScanned: onScanned)
                                            },
                                            // FRI-R15a: why each wine of a table goes with its dish.
                                            explainer: DevicePairingExplainer())
            .makeViewModel(onFriendsChange: { [weak self] in
                guard let self, let home = self.home else { return }
                if self.isLoadingTabs {
                    self.friendsChangedWhileLoading = true
                } else {
                    Task { await home.load() }
                }
            }, onAddFriends: { [weak self] in self?.openAddFriends() },
            // FRI-R11c: "Add to cellar" on a wine a friend sent opens the same new note as the Home.
            onAddToCellar: { [weak self] wine in self?.openNewNote(from: .friends, for: wine) },
            onHasFriends: { [weak self] in self?.friendsFound() },
            // FRI-R20: "Cancel" on the choice the Home opened goes back to the Home.
            onBackToHome: { [weak self] in self?.selectedTab = .home })
        // FRI-R11c: a tapped push opens the wine in the Friends tab, now or once it is there.
        SharedWinePushes.shared.onOpen = { [weak self] id in self?.openSharedWine(id) }

        learn = learn ?? LearnFactory(
            catalog: courses,
            learning: learning,
            profiles: profiles
        ).makeViewModel(onProgressChange: { [weak self] in
                self?.learningChanged()
            }
        )

        // ONB-R01: everything the tabs show loads under the Splash, at once and off the main thread, so the Home is
        // usable as soon as it is seen: the Home itself, the Cellar, You and Friends, the day's catalog changes and the
        // contributions. Nothing of it is left to start behind the Home.
        isLoadingTabs = true
        friendsChangedWhileLoading = false
        defer { isLoadingTabs = false }
        let (cellar, you, friends) = (cellarTab, you, friends)
        let reads: [AppTab: Task<Void, Never>] = [
            .cellar: Task { await cellar?.prefetch() },
            .you: Task { await you?.prefetch() },
            .friends: Task { await friends?.prefetch() }
        ]
        let others = Task { await self.loadOtherTabs(reads: Array(reads.values)) }
        prefetchTask = others
        // Meanwhile each tab is built under the Splash as its data comes in, while the main thread mostly waits.
        async let warmed: Void = warmTabs(after: reads)
        try await withTaskCancellationHandler {
            try await self.home?.prepare()
        } onCancel: {
            others.cancel()
        }
        try Task.checkCancellation()
        await Self.wait(for: others, atMost: Self.networkWaitLimit)
        try Task.checkCancellation()
        // A friend came or left while the Home was read: it is read again, still under the Splash.
        if friendsChangedWhileLoading {
            friendsChangedWhileLoading = false
            await home?.load()
        }
        await home?.refreshNotifications()
        try Task.checkCancellation()

        // Done before a tab is chosen for the user.
        await warmed

        if quizExit == .youMap {
            // The redone Quiz replaced the map: You › Map opens on the new one, not the one You still holds.
            await you?.reloadMap()
            try Task.checkCancellation()
            selectedTab = .you
            you?.tab = .map
        } else {
            selectedTab = .home
        }

        let showTour = GuidedTour.shouldShow(
            quizExit: quizExit,
            seenTours: profile?.seenTours ?? []
        )

        tour = showTour
            ? GuidedTourViewModel(
                firstName: profile?.firstName ?? ""
            ) { [weak self] in
                self?.finishTour()
            }
            : nil

        onboarding = nil
        quiz = nil
        route = .tabs(showTour: showTour)
    }

    /// Builds every tab but the Home under the Splash, so none is built on its first tap. The system's tabs only
    /// build a tab once it is chosen, and the first build of one (its views, layout, layers, the first use of its
    /// types and of its shaders) held the tap for a third of a second. Each tab is built once its data is in: a tab
    /// out of sight is not drawn again, so a list that came in after it was built would still be built on the tap.
    /// The tab with nothing to read goes first, the others as their reads end, one at a time, so the Home's reads
    /// coming back are never held long; a read the Splash stops waiting for is not waited for here either. The Home
    /// is built last, as before, once its data is in.
    private func warmTabs(after reads: [AppTab: Task<Void, Never>]) async {
        let tabs = AppTab.allCases.filter { $0 != .home }
        guard !tabs.isEmpty else { return }
        isWarmingTabs = true
        defer { isWarmingTabs = false }
        // Until the root view can draw them, a tab chosen here would not be built.
        while !canBuildTabs {
            guard !Task.isCancelled else { return }
            await DisplayFrame.next()
        }
        let limit = Self.networkWaitLimit
        await withTaskGroup(of: AppTab.self) { group in
            for tab in tabs {
                group.addTask {
                    if let read = reads[tab] { await Self.wait(for: read, atMost: limit) }
                    return tab
                }
            }
            for await tab in group {
                guard !Task.isCancelled else { return }
                selectedTab = tab
                mountsTabs = true
                // Built and handed to the render server in the first frame; the second lets it draw.
                await DisplayFrame.next()
                await DisplayFrame.next()
            }
        }
    }

    /// The root view's fonts and glass are ready and the Splash hides the screen: the tabs can be drawn, and so
    /// built, under it.
    func tabsCanBeBuilt() {
        canBuildTabs = true
    }

    /// The Splash has faded out over the next screen. Only what asks the user waits for this (the notifications);
    /// over the Onboarding, the catalog import starts, as the Onboarding has nothing to wait for it.
    func splashRevealed() {
        content.screenRevealed()
        if pushesAwaitReveal, route != .launching {
            pushesAwaitReveal = false
            prepareSharedWinePushes()
        }
    }

    /// FRI-R11c: with a friend, notifications are asked for; never over the Splash.
    private func friendsFound() {
        if route == .launching || isLoadingTabs {
            pushesAwaitReveal = true
        } else {
            prepareSharedWinePushes()
        }
    }

    /// The Cellar, You and Friends read their data under the Splash, alongside the Home, so each opens complete on
    /// the first visit; the day's catalog changes and the contributions go then too. The reads run on the stores'
    /// own queues; only their results come back to the main thread.
    /// `reads` are the tabs' own reads, started apart so each tab can be built as soon as its read ends; they are
    /// cancelled with the rest.
    private func loadOtherTabs(reads: [Task<Void, Never>]) async {
        let content = content
        async let syncCatalog: Void = content.waitForDailySync()
        async let contribute: Void = contributions()
        async let republish: Void = republishIfStale()
        await withTaskCancellationHandler {
            for read in reads { await read.value }
        } onCancel: {
            for read in reads { read.cancel() }
        }
        _ = await (syncCatalog, contribute, republish)
    }

    /// Waits for `work` or for `limit`, whichever comes first; the work goes on after.
    private static func wait(for work: Task<Void, Never>, atMost limit: Duration) async {
        let race = LaunchRace()
        await withCheckedContinuation { continuation in
            race.continuation = continuation
            race.timer = Task { @MainActor in
                try? await Task.sleep(for: limit)
                race.finish()
            }
            Task { @MainActor in
                await work.value
                race.finish()
            }
        }
    }

    private var cellarFactory: CellarFactory {
        CellarFactory(cellar: cellar, maps: maps, rewriter: maps, wines: catalog, labelCatalog: catalog)
    }

    /// CELLAR-R14: the same new note from the Home and the Cellar. With a wine, from the Home's wine sheet, it opens
    /// on paper with that wine, asking about it; "Rate it again?" when it was rated before (CELLAR-R14a).
    /// `readsWineList`: the Home's `+`, where the camera also reads a restaurant's wine list (WINELIST-R01).
    private func openNewNote(from origin: AppTab, for wine: Wine? = nil, ratedVerdict: Verdict? = nil,
                             editing: CellarEntry? = nil, readsWineList: Bool = false) {
        guard newNote == nil else { return }
        wineList = readsWineList ? makeWineList() : nil
        let model = NewNoteViewModel(
            wine: wine, ratedVerdict: ratedVerdict, editing: editing,
            cellar: cellar, maps: maps, labelCatalog: catalog, reader: VisionLabelReader(),
            structurer: DeviceLabelStructurer(), pairer: DevicePairingSuggester(),
            wordChecker: DeviceChipWordChecker(), camera: DeviceCamera(),
            rewriter: maps, wines: catalog,
            onSaved: { [weak self] wineKey in self?.newNoteSaved(wineKey) })
        newNote = (origin, model)
    }

    /// WINELIST.md: the wine list of a restaurant, read by the camera and ranked for tonight.
    private func makeWineList() -> WineListViewModel {
        WineListViewModel(maps: maps, friends: friendsStore, recipes: catalog, labelCatalog: catalog,
                          reader: VisionWineListReader(), camera: DeviceCamera(),
                          onAddToCellar: { [weak self] wine in self?.wineListOrdered(wine) })
    }

    /// WINELIST-R08: the wine ordered from the list goes to a new note, on paper, as from the Home's wine sheet. The
    /// scan's sheet closes first, as it was; the note opens once it is gone. Each `+` makes the list anew.
    private func wineListOrdered(_ wine: Wine) {
        newNote = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            self?.openNewNote(from: .home, for: wine)
        }
    }

    /// FRI-R11c: with a friend, the user is asked for notifications, and the wines sent to them push.
    private func prepareSharedWinePushes() {
        guard let sharing = social as? any WineSharingService else { return }
        Task { [profiles] in
            guard let userID = try? await profiles.currentProfile()?.id else { return }
            await SharedWinePushes.shared.prepare(userID: userID, sharing: sharing)
        }
    }

    /// FRI-R11c: a tapped push opens the wine sent, full screen over the Friends tab.
    private func openSharedWine(_ id: String) {
        selectedTab = .friends
        guard let friends else { return }
        Task { await friends.openReceived(id) }
    }

    /// FRI-R12a: the new note's camera and label reading, handing over the wine it reads instead of saving a note.
    private static func makeWineScan(cellar: CellarStore, maps: PalateMapStore, catalog: CatalogStore,
                                     onScanned: @escaping (Wine) -> Void) -> NewNoteViewModel {
        NewNoteViewModel(
            cellar: cellar, maps: maps, labelCatalog: catalog, reader: VisionLabelReader(),
            structurer: DeviceLabelStructurer(), pairer: DevicePairingSuggester(),
            wordChecker: DeviceChipWordChecker(), camera: DeviceCamera(),
            rewriter: maps, wines: catalog, onScanned: onScanned, onSaved: { _ in })
    }

    func closeNewNote(from origin: AppTab) {
        guard newNote?.origin == origin else { return }
        newNote = nil
    }

    /// Both tabs refresh after a save, while the note closes over its originating tab.
    private func newNoteSaved(_ wineKey: String) {
        newNote = nil
        cellarTab?.newNoteSaved(wineKey)
        homeFollowsMap()
        Task { await friends?.cellarWineSaved(wineKey) }
        publishPublicProfile()
        sendContributions()
    }

    /// The labels read and not yet in the public catalog go to it as this user's contributions (ARCHITECTURE §4.3).
    /// Without an iCloud account or a network they wait for the next note or launch.
    private func sendContributions() {
        Task { await contributions() }
    }

    private func contributions() async {
        guard let userID = profile?.id else { return }
        let sync = catalogSync
        let logger = logger
        await Task.detached(priority: .utility) {
            do {
                try await sync.sendContributions(userID: userID)
            } catch {
                logger.info("Contributions wait: \(error.localizedDescription, privacy: .public)")
            }
        }.value
    }

    /// FRI-R06: "Add friends to compare maps" opens the contacts list of the Onboarding, for the user's account.
    private func openAddFriends() {
        guard let profile else { return }
        addFriends = OnboardingFactory(auth: auth, profiles: profiles, maps: maps, social: social, cloud: cloud,
                                       accountLookup: accountLookup, contacts: DeviceContacts(), friends: friendsStore)
            .makeAddFriends(profile: profile) { [weak self] in self?.closeAddFriends() }
    }

    /// Closing reads the friends again: the requests just sent show as "Requested" in Quick add.
    func closeAddFriends() {
        addFriends = nil
        guard let friends else { return }
        Task { await friends.reload() }
    }

    /// HOME-R04b: a friend request notification opens the Friends tab, read again so the request the Home just saw is
    /// there to answer (FRI-R08a).
    private func openFriendRequests() {
        selectedTab = .friends
        guard let friends else { return }
        Task { await friends.reload() }
    }

    /// FRI-R20: "Set a table with your friends" opens the choice of who comes.
    private func openFriendsSelection() {
        selectedTab = .friends
        friends?.startSelectingFromHome()
    }

    /// HOME-R11: the match card opens that friend's profile, in the Friends tab, with no table set. Back returns home.
    private func openFriendMatch(_ id: String) {
        selectedTab = .friends
        guard let friends else { return }
        Task { await friends.openFriendFromHome(id) }
    }

    /// HOME-R04b: a new-friend notification opens only that friend's profile, in the Friends tab, with no table set.
    private func openFriendProfile(_ id: String) {
        selectedTab = .friends
        guard let friends else { return }
        Task { await friends.openFriendProfile(id) }
    }

    /// FRI-R15b: a table kept with "Save for later", from You › Settings › Tables, opens read only over the Friends
    /// tab.
    private func openSavedTable(_ id: String) {
        selectedTab = .friends
        guard let friends else { return }
        Task { await friends.openSavedTable(id) }
    }

    /// HOME-R17: the "axis that changed" card opens You › Map, at "Over time" (YOU-R03).
    private func openMapHistory() {
        you?.showMapHistory()
        selectedTab = .you
    }

    private func makeYou() -> YouViewModel {
        YouFactory(profiles: profiles, maps: maps, catalog: catalog, courses: courses, learning: learning, social: social,
                     reminders: reminders, scheduler: scheduler, cellar: cellar, friends: friendsStore)
            .makeViewModel(coordinator: YouCoordinator(
                     onRedoMap: { [weak self] in self?.openQuiz(.redo) },
                     onOpenLearn: { [weak self] in self?.selectedTab = .learn },
                     onOpenCourse: { [weak self] id in self?.openCourse(id) },
                     onOpenCertificate: { [weak self] id in
                         guard let learn = self?.learn else { return }
                         Task { await learn.showCertificate(courseID: id) }
                     },
                     onOpenTable: { [weak self] id in self?.openSavedTable(id) },
                     onSignOut: { [weak self] in self?.signOut() },
                     onAccountDeleted: { [weak self] in self?.accountDeleted() }))
    }

    /// HOME-R06a: a wine picked from a place of "Where your glass has been" opens its note in the Cellar.
    private func openCellarNote(_ wineKey: String) {
        selectedTab = .cellar
        cellarTab?.openNote(wineKey)
    }

    private func signOut() {
        UserDefaults.standard.set(true, forKey: Self.signedOutKey)
        resetTabs()
        openOnboarding()
    }

    private func accountDeleted() {
        UserDefaults.standard.removeObject(forKey: Self.signedOutKey)
        let sync = catalogSync
        Task.detached { try? await sync.forgetContributions() }
        resetTabs()
        openOnboarding()
    }

    private func openLearn(_ kind: CourseKind) {
        learn?.show(kind)
        selectedTab = .learn
    }

    private func openCourse(_ id: String, lessonID: String? = nil, overHome: Bool = false) {
        guard let learn, !isOpeningCourse else { return }
        isOpeningCourse = true
        courseOpensOverHome = overHome
        Task {
            await learn.openCourse(id: id, lessonID: lessonID)
            if learn.player == nil { isOpeningCourse = false }
        }
    }

    func lessonDidPresent() {
        guard isOpeningCourse else { return }
        isOpeningCourse = false
        // From the Home the lesson closes onto the Home; from elsewhere, onto Learn under it.
        if courseOpensOverHome {
            courseOpensOverHome = false
        } else {
            selectedTab = .learn
        }
    }

    /// A note rated, edited or deleted in the Cellar moved the map (CELLAR-R29): friends read it from the public
    /// profile, so it goes there too (FRI-R01a).
    private func noteChanged() {
        publishPublicProfile()
        homeFollowsMap()
    }

    /// HOME-R10c: a note saved, rated, edited or deleted may have moved the map, and every card of the Home follows
    /// it. On screen, the Home is read again at once, under the curtain of every card. Away, its cards go under their
    /// curtains now and the Home is read once, the next time it is shown, however many notes changed meanwhile: the
    /// user sees the cards load and come back new.
    private func homeFollowsMap() {
        guard let home else { return }
        if selectedTab == .home {
            Task { await home.reload() }
        } else {
            home.palateChanged()
        }
    }

    private func learningChanged() {
        Task { await home?.load() }
        // You reloads on entry. Refresh immediately if it is already visible.
        if selectedTab == .you, let you {
            Task { await you.load() }
        }
    }

    private func resetTabs() {
        prefetchTask?.cancel()
        prefetchTask = nil
        friendsChangedWhileLoading = false
        pushesAwaitReveal = false
        isOpeningCourse = false
        courseOpensOverHome = false
        profile = nil
        home = nil
        you = nil
        learn = nil
        cellarTab = nil
        friends = nil
        addFriends = nil
        newNote = nil
        wineList = nil
        tour = nil
        selectedTab = .home
    }

    private func restoreReminder() {
        let reminders = reminders
        let scheduler = scheduler
        Task { await scheduler.schedule(try? await reminders.reminder()) }
    }

    private func finishTour() {
        tour = nil
        profile?.seenTours.insert(GuidedTour.tourID)
        let profiles = profiles
        Task { try? await profiles.markTourSeen(GuidedTour.tourID) }
    }

    /// FRI-R01a: friends read the match against the public profile, so it follows every change to the map.
    private func publishPublicProfile() {
        guard profile != nil else { return }
        let profiles = profiles
        let maps = maps
        let cellar = cellar
        let sync = PublicProfileSync(social: social)
        let logger = logger
        Task.detached {
            // As stored, not the copy read at launch: the name, the photo and the handle may have changed since.
            guard let profile = try? await profiles.currentProfile(), let map = try? await maps.currentMap() else { return }
            // FRI-R11d: friends see the grapes and regions of the wines rated Yes or Maybe.
            let liked = LikedOrigins(entries: (try? await cellar.entrySummaries()) ?? [])
            do {
                try await sync.publish(profile, map: map, liked: liked)
            } catch {
                logger.info("Public profile not published: \(error.localizedDescription)")
            }
        }
    }

    /// FRI-R01a: at launch, the public profile is written again when it differs from the device: a change that did
    /// not publish, or a publish that failed offline. Without a network it waits for the next launch or change.
    private func republishIfStale() async {
        guard profile != nil else { return }
        let profiles = profiles
        let maps = maps
        let cellar = cellar
        let sync = PublicProfileSync(social: social)
        let handles = HandleRegistry(social: social, profiles: profiles)
        let logger = logger
        await Task.detached(priority: .utility) {
            // YOU-R14b: an account without a handle reserves one from its name, before the profile is published.
            // Offline, it waits for the next launch.
            do {
                try await handles.ensureHandle()
            } catch {
                logger.info("Handle not reserved: \(error.localizedDescription, privacy: .public)")
            }
            // The handles let go 30 days ago are freed for others, without holding the Splash.
            Task.detached(priority: .background) { try? await handles.freeExpiredHandles() }
            guard let profile = try? await profiles.currentProfile(), let map = try? await maps.currentMap() else { return }
            let liked = LikedOrigins(entries: (try? await cellar.entrySummaries()) ?? [])
            do {
                if try await sync.publishIfStale(profile, map: map, liked: liked) {
                    logger.info("Public profile was stale: published again")
                }
            } catch {
                logger.info("Public profile not checked: \(error.localizedDescription, privacy: .public)")
            }
        }.value
    }
    
    private func navigate(
        _ operation: @escaping @MainActor () async throws -> Void
    ) {
        guard navigationTask == nil else { return }

        launchError = nil
        route = .launching
        mountsTabs = false
        // The Splash fades in now: the root view says when it covers the screen.
        canBuildTabs = false

        navigationTask = Task {
            defer { navigationTask = nil }

            do {
                try await operation()
            } catch is CancellationError {
                return
            } catch {
                launchError = error.localizedDescription
            }
        }
    }

    func stop() async {
        navigationTask?.cancel()
        await content.stop()
        await navigationTask?.value
        navigationTask = nil
    }
}

/// The first of two tasks to finish resumes the wait (`AppCoordinator.wait(for:atMost:)`).
@MainActor
private final class LaunchRace {
    var continuation: CheckedContinuation<Void, Never>?
    var timer: Task<Void, Never>?

    func finish() {
        timer?.cancel()
        continuation?.resume()
        continuation = nil
    }
}
