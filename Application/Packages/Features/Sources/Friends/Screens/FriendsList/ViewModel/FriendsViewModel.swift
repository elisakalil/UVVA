import Combine
import Core
import CoreUI
import Foundation
import OSLog

/// The Friends tab (FRIENDS.md §4): requests, friends and Quick add. Every change shows at once and is taken back
/// if the public database refuses it.
@MainActor
public final class FriendsViewModel: FriendsViewModelProtocol {
    @Published public private(set) var uiModel = FriendsUIModel()
    @Published public private(set) var profile: FriendProfileViewModel?
    @Published public private(set) var groupTable: GroupTableViewModel?
    /// HOME-R11: the friend opened from the Home's match card, in a sheet over the Home; loading while the friends
    /// are read.
    @Published public private(set) var homeFriend: HomeFriend?
    public var isFriendOverHome: Bool { homeFriend != nil }
    /// CELLAR-R16c: the wine the Home's scanner read for friends, in Friend Wine over the Home.
    @Published public private(set) var homeScannedWine: HomeScannedWine?
    /// The scanned wine's host while its sheet goes away, for "Add to cellar" to run once it is gone.
    private var dismissedScan: (any ScannedWineHost)?
    /// True while a wine read at the Home goes to the Cellar: its new note opens over the Home.
    public private(set) var isAddingScannedFromHome = false

    /// No push yet (D10): the requests are read when the tab opens, at most this often.
    static let refreshInterval: TimeInterval = 30
    /// D6: a table seats six, the user and five friends.
    static let maxFriendsAtTable = 5

    private var content = FriendsContentModel() { didSet { refresh() } }
    private var isInviting = false { didSet { refresh() } }
    private var isSelecting = false { didSet { refresh() } }
    /// FRI-R20: the choice was opened from the Home, so "Cancel" takes the user back there.
    private var selectionReturnsHome = false
    /// In the order they were picked.
    private var selected: [String] = [] { didSet { refresh() } }
    private var query = "" { didSet { refresh() } }
    /// FRI-R07c: the handle lookup under way, replaced by each new letter.
    private var handleTask: Task<Void, Never>?
    /// FRI-R07: the contacts lookup under way, beside the rest of the tab, replaced by each new one.
    private var suggestionsTask: Task<Void, Never>?
    /// How long the search waits for the typing to stop before it asks the public database.
    static let handleSearchDelay = Duration.milliseconds(450)
    private var lastRefresh: Date?
    /// The read under way. The tab built under the Splash asks for its own while the Splash's read is still out: it
    /// waits for that one instead of asking the public database a second time.
    private var updating: Task<Void, Never>?
    /// FRI-R11c: the wine received open in its sheet, the wines the Cellar held when it opened, and the one handed to
    /// the new note once it is gone.
    private var openedReceived: ReceivedWine? { didSet { refresh() } }
    private var cellarWineKeys: Set<String> = []
    private var wineForCellar: Wine?
    private var toldHasFriends = false
    private var toastTask: Task<Void, Never>?
    /// FRI-R15b: a kept table opened from You.
    private var openedSavedTable: SavedTable? { didSet { refresh() } }

    private let loadUser: any LoadUserUseCaseProtocol
    private let refreshFriends: any RefreshFriendsUseCaseProtocol
    private let findQuickAdd: any FindQuickAddUseCaseProtocol
    private let sendRequest: any SendFriendRequestUseCaseProtocol
    private let declineRequest: any DeclineRequestUseCaseProtocol
    private let dismiss: any DismissSuggestionUseCaseProtocol
    private let cancel: any CancelRequestUseCaseProtocol
    private let contacts: any ContactsAccessUseCaseProtocol
    private let lastTable: any LastTableUseCaseProtocol
    private let shareWine: any ShareWineUseCaseProtocol
    private let cellarWines: any CellarWinesUseCaseProtocol
    private let pendingInvites: (any PendingInvitesUseCaseProtocol)?
    private let savedTables: (any SavedTablesUseCaseProtocol)?
    private let findByHandle: (any FindByHandleUseCaseProtocol)?
    /// The friend, the user, and whether the profile opens with the table set (HOME-R11).
    private let makeProfile: (Friend, FriendsUser, _ setsTable: Bool, _ owner: FriendsViewModel) -> FriendProfileViewModel
    private let makeGroupTable: ([Friend], FriendsUser, _ owner: FriendsViewModel) -> GroupTableViewModel
    private let toastDuration: Duration
    private let now: () -> Date
    /// The friends changed: the app tells the Home (HOME-R11).
    private let onFriendsChange: () -> Void
    /// FRI-R06: the app opens the contacts list of the Onboarding.
    private let onAddFriends: () -> Void
    /// "Add to cellar" on a wine received: the app opens the Cellar's new note.
    private let onAddToCellar: (Wine) -> Void
    /// FRI-R11c: the user has a friend, so the app asks to send pushes for the wines they will send. Once per session.
    private let onHasFriends: () -> Void
    /// FRI-R20: "Cancel" on a choice opened from the Home: the app goes back to the Home tab.
    private let onBackToHome: () -> Void
    private let analytics: any Analytics
    private let logger = Logger(subsystem: "app.uvva", category: "friends")

    init(loadUser: any LoadUserUseCaseProtocol, refreshFriends: any RefreshFriendsUseCaseProtocol,
         findQuickAdd: any FindQuickAddUseCaseProtocol, sendRequest: any SendFriendRequestUseCaseProtocol,
         declineRequest: any DeclineRequestUseCaseProtocol, dismiss: any DismissSuggestionUseCaseProtocol,
         cancel: any CancelRequestUseCaseProtocol, contacts: any ContactsAccessUseCaseProtocol,
         lastTable: any LastTableUseCaseProtocol,
         shareWine: any ShareWineUseCaseProtocol = ShareWineUseCase(sharing: nil, wines: nil),
         cellarWines: any CellarWinesUseCaseProtocol = CellarWinesUseCase(cellar: nil),
         pendingInvites: (any PendingInvitesUseCaseProtocol)? = nil,
         savedTables: (any SavedTablesUseCaseProtocol)? = nil,
         findByHandle: (any FindByHandleUseCaseProtocol)? = nil,
         makeProfile: @escaping (Friend, FriendsUser, Bool, FriendsViewModel) -> FriendProfileViewModel,
         makeGroupTable: @escaping ([Friend], FriendsUser, FriendsViewModel) -> GroupTableViewModel,
         toastDuration: Duration = .seconds(3), now: @escaping () -> Date = Date.init,
         onFriendsChange: @escaping () -> Void = {}, onAddFriends: @escaping () -> Void = {},
         onAddToCellar: @escaping (Wine) -> Void = { _ in }, onHasFriends: @escaping () -> Void = {},
         onBackToHome: @escaping () -> Void = {}, analytics: any Analytics = NoopAnalytics()) {
        self.analytics = analytics
        self.loadUser = loadUser
        self.refreshFriends = refreshFriends
        self.findQuickAdd = findQuickAdd
        self.sendRequest = sendRequest
        self.declineRequest = declineRequest
        self.dismiss = dismiss
        self.cancel = cancel
        self.contacts = contacts
        self.lastTable = lastTable
        self.shareWine = shareWine
        self.cellarWines = cellarWines
        self.pendingInvites = pendingInvites
        self.savedTables = savedTables
        self.findByHandle = findByHandle
        self.onAddToCellar = onAddToCellar
        self.onHasFriends = onHasFriends
        self.onBackToHome = onBackToHome
        self.makeProfile = makeProfile
        self.makeGroupTable = makeGroupTable
        self.toastDuration = toastDuration
        self.now = now
        self.onFriendsChange = onFriendsChange
        self.onAddFriends = onAddFriends
        refresh()
    }

    public func load() async { await update(force: false) }

    /// Reads ahead of the first visit, when the tabs open, so Friends shows at once.
    public func prefetch() async {
        guard lastRefresh == nil else { return }
        await update(force: false)
    }

    /// Only what the phone keeps (the user and the friends of the last read), so the Splash waits for no network:
    /// the tab is built with these, and `prefetch()` then brings the requests and the rest. Run it before
    /// `prefetch()`, never alongside it, or the friends just read could be put back to the kept ones.
    public func prefetchKept() async {
        guard lastRefresh == nil, updating == nil else { return }
        do {
            content.user = try await loadUser.execute()
        } catch {
            logger.error("Friends: profile did not load: \(error.localizedDescription, privacy: .public)")
        }
        guard content.user != nil, lastRefresh == nil else { return }
        content.snapshot.friends = await refreshFriends.cached()
        if !content.snapshot.friends.isEmpty { content.isReady = true }
        content.contactsAccess = contacts.current()
    }

    public func reload() async { await update(force: true) }

    private func update(force: Bool) async {
        if let updating {
            await updating.value
            // A pull to refresh still reads again; a visit takes the read just done.
            guard force else { return }
        }
        let task = Task { await read(force: force) }
        updating = task
        await task.value
        if updating == task { updating = nil }
    }

    private func read(force: Bool) async {
        do {
            // Every time: the map moves with each rating, and every compatibility with it.
            content.user = try await loadUser.execute()
        } catch {
            logger.error("Friends: profile did not load: \(error.localizedDescription, privacy: .public)")
        }
        guard let user = content.user else {
            content.isReady = true
            return
        }
        if lastRefresh == nil {
            content.snapshot.friends = await refreshFriends.cached()
            if !content.snapshot.friends.isEmpty { content.isReady = true }
        }
        content.contactsAccess = contacts.current()

        if !force, let lastRefresh, now().timeIntervalSince(lastRefresh) < Self.refreshInterval {
            // Access given in the Settings since the last read: the contacts are looked up now, not at the next one.
            if content.contactsAccess == .granted, !content.hasLookedUpContacts, suggestionsTask == nil {
                lookUpSuggestions()
            }
            return
        }
        lastRefresh = now()
        let before = Set(content.snapshot.friends.map(\.id))
        do {
            content.snapshot = try await refreshFriends.execute(userID: user.id)
        } catch {
            logger.error("Friends did not refresh: \(error.localizedDescription, privacy: .public)")
        }
        content.isLoading = false
        // Reading the address book and asking the public database takes a while: the tab shows without waiting.
        let suggestions = lookUpSuggestions()
        let received = await shareWine.received(userID: user.id)
        cellarWineKeys.formUnion(await cellarWines.wineKeys())
        content.received = received.filter { isVisibleInReceivedCarousel($0) }
        content.invites = await pendingInvites?.execute() ?? []
        content.isReady = true
        if Set(content.snapshot.friends.map(\.id)) != before { onFriendsChange() }
        if !content.snapshot.friends.isEmpty, !toldHasFriends {
            toldHasFriends = true
            onHasFriends()
        }
        await suggestions.value
    }

    public func cellarWineSaved(_ wineID: String) async {
        cellarWineKeys.insert(wineID)
        content.received.removeAll { $0.wine.id == wineID }
        async let profileUpdate: Void = profile?.cellarWineSaved(wineID) ?? ()
        let homeProfile = homeFriend?.profile
        async let homeUpdate: Void = homeProfile?.cellarWineSaved(wineID) ?? ()
        async let tableUpdate: Void = groupTable?.cellarWineSaved(wineID) ?? ()
        _ = await (profileUpdate, homeUpdate, tableUpdate)
    }

    // MARK: FRI-R11c · Sent to you

    public func openReceived(_ id: String) async {
        cellarWineKeys.formUnion(await cellarWines.wineKeys())
        let fetched: ReceivedWine?
        if let known = content.received.first(where: { $0.id == id }) {
            fetched = known
        } else {
            // From a push, before the tab read it.
            fetched = await shareWine.received(id: id)
            if let fetched, isVisibleInReceivedCarousel(fetched) {
                content.received.insert(fetched, at: 0)
            }
        }
        guard let fetched else { return }
        // From a push, over whatever was open: it closes first, so the wine can open over the tab.
        if profile != nil || homeFriend != nil || groupTable != nil || isInviting {
            profile = nil
            homeFriend = nil
            groupTable = nil
            isInviting = false
            try? await Task.sleep(for: .milliseconds(600))
        }
        openedReceived = fetched
    }

    public func dismissReceived(_ id: String) {
        guard let wine = content.received.first(where: { $0.id == id }) else { return }
        UserDefaults.standard.set(wine.sentAt, forKey: receivedDismissalKey(wine))
        content.received.removeAll { $0.id == id }
    }

    private func isVisibleInReceivedCarousel(_ wine: ReceivedWine) -> Bool {
        !cellarWineKeys.contains(wine.wine.id) && !isReceivedDismissed(wine)
    }

    private func isReceivedDismissed(_ wine: ReceivedWine) -> Bool {
        guard let dismissed = UserDefaults.standard.object(forKey: receivedDismissalKey(wine)) as? Date else {
            return false
        }
        return wine.sentAt <= dismissed
    }

    // The shared record ID includes the recipient and is reused when the wine is sent again.
    private func receivedDismissalKey(_ wine: ReceivedWine) -> String {
        "friends.dismissedReceivedWine." + wine.id
    }

    public func closeReceived() { openedReceived = nil }

    // MARK: FRI-R15b · Saved tables

    /// A table kept with "Save for later", opened from You › Settings › Tables: read only, over the tab.
    public func openSavedTable(_ id: String) async {
        openedSavedTable = await savedTables?.load().first { $0.id == id }
    }

    public func closeSavedTable() { openedSavedTable = nil }

    public func addReceivedToCellar() {
        wineForCellar = openedReceived?.wine
        openedReceived = nil
    }

    public func receivedDismissed() {
        guard let wine = wineForCellar else { return }
        wineForCellar = nil
        onAddToCellar(wine)
    }

    /// Quick add leaves out friends and whoever already asked the user. Those the user asked are kept for their
    /// contact name at the end of the list (FRI-R04b), out of the strip.
    /// FRI-R07: Quick add looks the contacts up on its own, so nothing on the tab waits for it.
    @discardableResult
    private func lookUpSuggestions() -> Task<Void, Never> {
        suggestionsTask?.cancel()
        let task = Task {
            await findSuggestions()
            if !Task.isCancelled { suggestionsTask = nil }
        }
        suggestionsTask = task
        return task
    }

    private func findSuggestions() async {
        guard let user = content.user else { return }
        let excluding = Set(content.snapshot.friends.map(\.id)).union(content.snapshot.incoming.map(\.id))
        let withAccess = content.contactsAccess == .granted
        let found = await findQuickAdd.execute(userID: user.id, excluding: excluding)
        // A newer lookup took over: its answer is the one that shows.
        guard !Task.isCancelled else { return }
        content.suggestions = found
        if withAccess { content.hasLookedUpContacts = true }
    }

    // MARK: FRI-R08a · Pedidos recebidos

    /// Accepting sends the request back: both are friends at once.
    public func accept(_ id: String) async {
        guard let user = content.user, let request = content.snapshot.incoming.first(where: { $0.id == id }) else { return }
        let before = content.snapshot
        content.snapshot.incoming.removeAll { $0.id == id }
        content.snapshot.friends.append(Friend(id: request.id, name: request.name, map: request.map, addedAt: now(),
                                               photo: request.photo, handle: request.handle))
        do {
            try await sendRequest.execute(from: user.id, to: id)
            analytics.track(.friendRequestAnswered(accepted: true))
            showNewFriend(request.name)
            onFriendsChange()
        } catch {
            logger.error("Accept failed: \(error.localizedDescription, privacy: .public)")
            content.snapshot = before
        }
    }

    /// The request goes, and the sender is not told.
    public func decline(_ id: String) async {
        content.snapshot.incoming.removeAll { $0.id == id }
        do {
            try await declineRequest.execute(id)
            analytics.track(.friendRequestAnswered(accepted: false))
        } catch {
            logger.error("Decline was not kept: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: FRI-R07 a R09 · Quick add

    public func add(_ id: String) async {
        guard let user = content.user, !content.snapshot.requested.contains(id) else { return }
        content.snapshot.requested.insert(id)
        // FRI-R07c: someone found by their handle waits, faded, at the end of the list, by the name they go by.
        let foundByHandle: Bool
        if case let .found(match) = content.handleSearch, match.id == id { foundByHandle = true } else { foundByHandle = false }
        if case let .found(match) = content.handleSearch, match.id == id {
            content.snapshot.requestedNames[id] = match.name
            content.snapshot.requestedPhotos[id] = match.photo
        }
        do {
            try await sendRequest.execute(from: user.id, to: id)
            analytics.track(.friendRequestSent(via: foundByHandle ? .handle : .quickAdd))
        } catch {
            logger.error("Request was not sent: \(error.localizedDescription, privacy: .public)")
            content.snapshot.requested.remove(id)
        }
    }

    public func cancelRequest(_ id: String) async {
        guard let user = content.user, content.snapshot.requested.contains(id) else { return }
        content.snapshot.requested.remove(id)
        do {
            try await cancel.execute(from: user.id, to: id)
        } catch {
            logger.error("Request was not taken back: \(error.localizedDescription, privacy: .public)")
            content.snapshot.requested.insert(id)
        }
    }

    public func dismissSuggestion(_ id: String) async {
        content.suggestions.removeAll { $0.id == id }
        do {
            try await dismiss.execute(id)
        } catch {
            logger.error("Dismissal was not kept: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// FRI-R07a: asks again; with access given, the suggestions come in.
    public func askForContacts() async {
        content.contactsAccess = await contacts.request()
        await lookUpSuggestions().value
    }

    /// FRI-R06 "Invite friends": asks for the contacts first if iOS never did, then opens the contacts
    /// list at once, while Quick add fills in behind it. Refused, nothing opens: the tab offers the Settings instead.
    public func addFriends() async {
        if content.contactsAccess == .notDetermined {
            content.contactsAccess = await contacts.request()
            lookUpSuggestions()
        }
        guard content.contactsAccess == .granted else { return }
        onAddFriends()
    }

    // MARK: FRI-R10 · Um amigo

    public func openFriend(_ id: String) {
        open(id)
    }

    /// Closes the friend on screen: the one over the Home (HOME-R11) first, since it covers the tab.
    public func closeFriend() {
        if homeFriend != nil {
            homeFriend = nil
        } else {
            profile = nil
        }
    }

    /// HOME-R04b: a new-friend notification opens only that friend's profile, on its Map, with no table set. The
    /// friend may have just come in, so the public database is read again when they are not in the list yet.
    public func openFriendProfile(_ id: String) async {
        await load()
        if !content.snapshot.friends.contains(where: { $0.id == id }) { await reload() }
        open(id)
    }

    /// HOME-R11: the Home's match card opens that friend's profile, with no table set, in a sheet over the Home. A
    /// friend already read opens at once; otherwise the sheet shows the loading until the friends are read.
    public func openFriendFromHome(_ id: String) async {
        if let ready = makeProfile(for: id) {
            homeFriend = HomeFriend(id: id, profile: ready)
            return
        }
        homeFriend = HomeFriend(id: id, profile: nil)
        await load()
        if !content.snapshot.friends.contains(where: { $0.id == id }) { await reload() }
        // Closed while the friends were read: it stays closed.
        guard homeFriend?.id == id else { return }
        if let ready = makeProfile(for: id) {
            homeFriend = HomeFriend(id: id, profile: ready)
        } else {
            homeFriend = nil
        }
    }

    /// HOME-R11, FRI-R17: the Home's match card opens the last table; before any, the table with the only friend.
    public func openLastTable() async {
        await load()
        let friends = content.snapshot.friends
        let saved = await lastTable.load()
        if let saved, saved.count >= 2 {
            let members = saved.compactMap { id in friends.first { $0.id == id } }
            if members.count >= 2 { return openGroupTable(members) }
        }
        let id: String? = if let saved, saved.count == 1, friends.contains(where: { $0.id == saved[0] }) {
            saved[0]
        } else if friends.count == 1 {
            friends[0].id
        } else {
            nil
        }
        if let id { open(id, setsTable: true) }
    }

    private func open(_ id: String, setsTable: Bool = false) {
        guard let opened = makeProfile(for: id, setsTable: setsTable) else { return }
        profile = opened
    }

    private func makeProfile(for id: String, setsTable: Bool = false) -> FriendProfileViewModel? {
        guard let user = content.user, let friend = content.snapshot.friends.first(where: { $0.id == id }) else { return nil }
        return makeProfile(friend, user, setsTable, self)
    }

    /// CELLAR-R16c: every friend, for the scanner of a friend or a table to choose from.
    var allFriends: [Friend] { content.snapshot.friends }

    /// CELLAR-R16c: the friends the Home's scanner offers, none of them chosen; read first when they are not yet.
    public func scanCompanions() async -> [ScanCompanion] {
        await load()
        return ScanCompanions.offer(content.snapshot.friends, selected: [])
    }

    /// CELLAR-R16c: a wine read at the Home for friends chosen in the scanner opens straight in Friend Wine, over the
    /// Home where the scanner was: on the two maps for one friend, on every map for more. No profile or table shows
    /// first; they only read the wine against the maps and send it.
    public func openScanned(_ wine: Wine, for ids: [String]) async {
        await load()
        let chosen = ScanCompanions.friends(ids, in: content.snapshot.friends)
        guard let user = content.user, let first = chosen.first else { return }
        if chosen.count == 1 {
            guard let ready = makeProfile(for: first.id) else { return }
            ready.openScanned(wine, for: chosen)
            homeScannedWine = HomeScannedWine(id: wine.id, host: ready)
        } else {
            let table = makeGroupTable(chosen, user, self)
            table.openScanned(wine, for: chosen)
            homeScannedWine = HomeScannedWine(id: wine.id, host: table)
        }
    }

    /// The scanned wine's sheet closes; "Add to cellar" runs once it is gone (`scannedWineDismissed`).
    public func closeScannedWine() {
        guard let scanned = homeScannedWine else { return }
        dismissedScan = scanned.host
        homeScannedWine = nil
    }

    /// The scanned wine's sheet is gone: a wine added to the Cellar opens its new note, over the Home.
    public func scannedWineDismissed() {
        guard let host = dismissedScan else { return }
        dismissedScan = nil
        isAddingScannedFromHome = true
        host.wineDismissed()
        isAddingScannedFromHome = false
    }

    /// D4: the friend leaves the list, and the profile closes.
    func friendRemoved(_ id: String) {
        profile = nil
        homeFriend = nil
        content.snapshot.friends.removeAll { $0.id == id }
        onFriendsChange()
    }

    // MARK: Busca

    public func updateQuery(_ query: String) {
        self.query = query
        searchHandle(in: query)
    }

    /// FRI-R07c: typed with the `@`, the handle is looked up in the public database once the typing stops; only a
    /// whole valid handle is asked about.
    private func searchHandle(in query: String) {
        handleTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let handle = Handle.normalized(trimmed)
        guard trimmed.hasPrefix("@"), Handle.isValid(handle), let findByHandle, let user = content.user else {
            content.handleSearch = .none
            return
        }
        if case let .found(match) = content.handleSearch, match.handle == handle { return }
        content.handleSearch = .searching(handle)
        handleTask = Task { [weak self] in
            try? await Task.sleep(for: Self.handleSearchDelay)
            guard !Task.isCancelled else { return }
            let match = try? await findByHandle.execute(handle, userID: user.id)
            guard !Task.isCancelled, let self else { return }
            self.content.handleSearch = match.map(HandleSearch.found) ?? .notFound(handle)
        }
    }

    // MARK: FRI-R18 · Mesa de grupo

    public func startSelecting() {
        selectionReturnsHome = false
        selected = []
        query = ""
        isSelecting = true
    }

    /// FRI-R20: "Find the perfect wine for everyone" on the Home. "Cancel" then goes back to the Home.
    public func startSelectingFromHome() {
        startSelecting()
        selectionReturnsHome = true
    }

    /// FRI-R18: "Cancel" ends the choice; opened from the Home, it also goes back there (FRI-R20).
    public func cancelSelecting() {
        isSelecting = false
        selected = []
        if selectionReturnsHome {
            selectionReturnsHome = false
            onBackToHome()
        }
    }

    /// Picks a friend, or un-picks one already picked. Past the size of the table (D6) nothing is added.
    public func toggle(_ id: String) {
        guard isSelecting else { return }
        if let index = selected.firstIndex(of: id) {
            selected.remove(at: index)
        } else if selected.count < Self.maxFriendsAtTable, content.snapshot.friends.contains(where: { $0.id == id }) {
            selected.append(id)
        }
    }

    /// "Find the wine for these [n]": opens the group table (FRI-R19).
    public func findBottle() {
        let members = selected.compactMap { id in content.snapshot.friends.first { $0.id == id } }
        guard members.count >= 2 else { return }
        // The table is set: closing it comes back to Friends, not to the Home.
        selectionReturnsHome = false
        isSelecting = false
        selected = []
        openGroupTable(members)
    }

    public func closeGroupTable() { groupTable = nil }

    private func openGroupTable(_ members: [Friend]) {
        guard let user = content.user else { return }
        groupTable = makeGroupTable(members, user, self)
    }

    // MARK: D2 · Convite

    public func openInvite() { isInviting = true }

    public func closeInvite() { isInviting = false }

    private func showNewFriend(_ name: String) {
        content.newFriendName = name
        toastTask?.cancel()
        toastTask = Task { [weak self, toastDuration] in
            try? await Task.sleep(for: toastDuration)
            guard !Task.isCancelled else { return }
            self?.content.newFriendName = nil
        }
    }

    private func refresh() {
        let builder = FriendsPresentationBuilder(content: content, resources: uiModel.resources)
        var model = uiModel
        model.countText = builder.countText
        let search = builder.search(query)
        model.friends = search.rows
        model.closestText = search.isApproximate
            ? uiModel.resources.closest(query.trimmingCharacters(in: .whitespaces)) : nil
        model.handleResult = builder.handleResult
        model.handleSearchText = builder.handleSearchText
        model.pending = builder.pending
        model.query = query
        model.isSearching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        model.requests = builder.requests
        model.received = builder.received
        model.openedSavedTable = openedSavedTable.map(SavedTableBuilder.sheet)
        model.receivedWine = openedReceived.flatMap { received in
            content.user.map { user in
                FriendWinePresentationBuilder(wine: received.wine, reader: .you(senderName: received.fromName, map: user.map),
                                              isInCellar: cellarWineKeys.contains(received.wine.id)).build()
            }
        }
        model.quickAdd = builder.quickAdd
        model.isEmpty = builder.isEmpty
        model.showsQuickAdd = builder.showsQuickAdd
        model.isLoading = content.isLoading
        model.isReady = content.isReady
        model.toastText = builder.toastText
        model.invite = builder.invite
        model.isInviting = isInviting && model.invite != nil
        model.canSelect = content.snapshot.friends.count >= 2
        model.isSelecting = isSelecting
        model.selectedIDs = Set(selected)
        model.selectButtonText = builder.selectButtonText(selected: selected.count)
        model.tableFullText = builder.tableFullText(selected: selected.count, limit: Self.maxFriendsAtTable)
        model.canFindBottle = selected.count >= 2
        uiModel = model
    }
}
