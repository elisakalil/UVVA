import Core
import Foundation
import Combine
import Match

@MainActor
public final class HomeViewModel: HomeViewModelProtocol {
    @Published public private(set) var uiModel = HomeUIModel()

    private var presentedDay: Date?
    /// What the cards on screen were built from, kept so the cards that follow the map can be read again alone.
    private var loaded: HomeLoadResultModel?
    /// The map moved while the Home was away (HOME-R10c): its cards are under their curtains, and the whole Home is
    /// read the next time it is shown.
    private var reloadPending = false
    private var loadTask: Task<Void, Error>?
    private var noticeTask: Task<Void, Never>?
    /// What friends sent and what was read, from the last read of the notifications (HOME-R04a). The list is worked
    /// out again from it on every load, so the bell is right at once; the public database is read again after.
    private var notificationSources = HomeNotificationSources()
    private var notificationsTask: Task<Void, Never>?
    /// When the notifications were last read: the Home read under the Splash is not read again as it first shows.
    private var notificationsReadAt: Date?

    private let loadHomeUseCase: any LoadHomeUseCaseProtocol
    private let loadPalateStateUseCase: any LoadPalateStateUseCaseProtocol
    private let loadTasteHistoryUseCase: (any LoadTasteHistoryUseCaseProtocol)?
    private let rankWinesUseCase: any RankWinesUseCaseProtocol
    private let addWineToCellarUseCase: any AddWineToCellarUseCaseProtocol
    private let loadNotificationsUseCase: (any LoadNotificationsUseCaseProtocol)?
    private let coordinator: any HomeCoordinatorProtocol
    private let now: () -> Date
    private let calendar: Calendar
    /// How long a notice stays (HOME-R24); injected so tests need not wait for it.
    private let noticeDuration: Duration
    /// The least time the curtain of HOME-R10c stays, so it is seen running and not as a flicker; injected so tests
    /// need not wait for it.
    private let curtainDuration: Duration
    /// HOME-R10c: how long the page takes to reflow when a read brings, removes or resizes a card
    /// (`HomeContent.reflow`); the curtains stay up that long, so they lift on cards already in place. Injected so
    /// tests need not wait for it.
    private let reflowDuration: Duration

    init(
        loadHomeUseCase: any LoadHomeUseCaseProtocol,
        loadPalateStateUseCase: any LoadPalateStateUseCaseProtocol,
        rankWinesUseCase: any RankWinesUseCaseProtocol,
        addWineToCellarUseCase: any AddWineToCellarUseCaseProtocol,
        loadNotificationsUseCase: (any LoadNotificationsUseCaseProtocol)? = nil,
        loadTasteHistoryUseCase: (any LoadTasteHistoryUseCaseProtocol)? = nil,
        coordinator: any HomeCoordinatorProtocol,
        now: @escaping () -> Date,
        calendar: Calendar,
        noticeDuration: Duration = .seconds(3),
        curtainDuration: Duration = .milliseconds(1800),
        reflowDuration: Duration = .milliseconds(450)
    ) {
        self.loadHomeUseCase = loadHomeUseCase
        self.loadPalateStateUseCase = loadPalateStateUseCase
        self.rankWinesUseCase = rankWinesUseCase
        self.curtainDuration = curtainDuration
        self.reflowDuration = reflowDuration
        self.addWineToCellarUseCase = addWineToCellarUseCase
        self.loadNotificationsUseCase = loadNotificationsUseCase
        self.loadTasteHistoryUseCase = loadTasteHistoryUseCase
        self.coordinator = coordinator
        self.now = now
        self.calendar = calendar
        self.noticeDuration = noticeDuration
    }

    /// Read each time the sheet opens, so a note saved meanwhile counts.
    public func loadTasteHistory() async {
        guard let loadTasteHistoryUseCase, let history = try? await loadTasteHistoryUseCase.execute() else { return }
        uiModel.tasteHistory = history
    }

    public func loadIfNeeded() async {
        guard uiModel.content == nil || presentedDay.map({ !calendar.isDate($0, inSameDayAs: now()) }) == true else {
            // Requests and wines may have come in while the Home was away (not when just read, under the Splash).
            if notificationsReadAt.map({ now().timeIntervalSince($0) > 30 }) ?? true {
                Task { await refreshNotifications() }
            }
            if reloadPending { await reload() }
            return
        }
        await load()
    }

    /// HOME-R10c: the map may have moved while the Home was away (a note saved, rated, edited or deleted). Every card
    /// goes under its curtain now, so the Home is never seen with the old cards as if they were current; nothing is
    /// read until the Home is shown again (`loadIfNeeded`), then the whole Home is read once, however many notes
    /// changed meanwhile.
    public func palateChanged() {
        reloadPending = true
        // Never shown yet: the first read has its own loading.
        if uiModel.content != nil { uiModel.isReloading = true }
    }

    /// HOME-R10c: reads again only what follows the map ("Wines for your palate" and the map the other cards are drawn
    /// on), under the curtain, and the tasted wines of "Where your glass has been" (HOME-R06). The rest of the Home is
    /// not read. If nothing those cards follow has changed (a note that only changed its text), there is no curtain
    /// and the catalog is not ranked; if only the Cellar's wines changed, the cards are built again without the
    /// curtain (HOME-R23).
    public func refreshMatches() async {
        // A read in flight may have started before the change: wait for it, then read on the new map.
        if let pending = loadTask { try? await pending.value }
        guard loaded != nil else { return await load() }
        // Another caller got here first; its read is as fresh as this one would be.
        if let loadTask { try? await loadTask.value; return }

        let task = Task {
            defer { self.loadTask = nil; self.uiModel.isRefreshingMatches = false }
            try await self.readMatches()
        }
        loadTask = task
        try? await task.value
    }

    private func readMatches() async throws {
        guard var result = loaded else { return }
        let state = try await loadPalateStateUseCase.execute()
        try Task.checkCancellation()

        let mapMoved = state.palateMap != result.model.palateMap
        let ratingsChanged = state.ratedVerdicts != result.model.ratedVerdicts || state.lastRating != result.model.lastRating
        let cellarChanged = state.cellarWineKeys != result.model.cellarWineKeys
        let tastedChanged = state.tasted != result.model.tasted
        guard mapMoved || ratingsChanged || cellarChanged || tastedChanged else { return }
        // A wine that left the Cellar is new again (HOME-R08a): only a new ranking brings it back.
        let cellarLostWines = !state.cellarWineKeys.isSuperset(of: result.model.cellarWineKeys)

        // A wine that only went to the Cellar or left it changes the list (HOME-R23) and nothing else: no curtain.
        let showsCurtain = mapMoved || ratingsChanged
        if showsCurtain { uiModel.isRefreshingMatches = true }
        let clock = ContinuousClock()
        let raised = clock.now

        result.model.palateMap = state.palateMap
        result.model.ratedVerdicts = state.ratedVerdicts
        result.model.lastRating = state.lastRating
        result.model.cellarWineKeys = state.cellarWineKeys
        result.model.tasted = state.tasted
        // The ranking depends on the map and on the Cellar, whose wines it leaves out (HOME-R08a). Ratings that left the
        // map where it was keep the one already read; wines that only went to the Cellar leave it without a new one.
        if mapMoved || cellarLostWines {
            result.model.catalog = try await rankWinesUseCase.execute(for: state.palateMap, excluding: state.cellarWineKeys)
        } else if cellarChanged {
            result.model.catalog = await rankWinesUseCase.narrow(result.model.catalog, excluding: state.cellarWineKeys)
        }
        try Task.checkCancellation()
        let cards = await buildCards(from: result.model, at: presentedDay ?? now())

        let rest = curtainDuration - (clock.now - raised)
        if showsCurtain, rest > .zero { try await Task.sleep(for: rest) }
        try Task.checkCancellation()
        let reflows = showsCurtain && changesLayout(cards)
        present(result, cards: cards, at: presentedDay ?? now(), holdingCurtains: reflows)
        if reflows { try await Task.sleep(for: reflowDuration) }
    }

    public func load() async {
        // A progress change requires a fresh read, even if an older Home snapshot is in flight.
        if let pending = loadTask { try? await pending.value }
        try? await prepare()
    }

    public func prepare() async throws {
        if let loadTask {
            try await loadTask.value
            try Task.checkCancellation()
            return
        }

        uiModel.isLoading = true
        let task = Task {
            defer { self.loadTask = nil; self.uiModel.isLoading = false }
            try await self.readHome()
        }
        loadTask = task

        try await task.value
        try Task.checkCancellation()
    }

    /// The map moved (a note saved, rated, edited or deleted): the match of every wine, "A wine for each strong trait",
    /// the axis that changed, the friends' match and both maps may all have moved, so the whole Home is read again,
    /// under the curtain of every card. The cards keep their place meanwhile; the new ones come in as the curtains
    /// lift.
    public func reload() async {
        if let pending = loadTask { try? await pending.value }
        // Never shown yet: the first read has its own loading.
        guard uiModel.content != nil else { return await load() }

        uiModel.isReloading = true
        let task = Task {
            // A change that came while this read ran keeps the curtains up until it is read too.
            defer { self.loadTask = nil; self.uiModel.isReloading = self.reloadPending }
            try await self.readHome(underCurtain: true)
        }
        loadTask = task
        try? await task.value
    }

    private func readHome(underCurtain: Bool = false) async throws {
        // A full read covers the map too; a change that arrives while it runs is read on the next visit.
        reloadPending = false
        let clock = ContinuousClock()
        let raised = clock.now
        let content = try await loadHomeUseCase.execute()
        try Task.checkCancellation()

        let date = now()
        let cards = await buildCards(from: content.model, at: date)
        try Task.checkCancellation()
        // The curtain is seen running, not as a flicker.
        let rest = curtainDuration - (clock.now - raised)
        if underCurtain, rest > .zero { try await Task.sleep(for: rest) }
        try Task.checkCancellation()
        // The new cards take their places under the curtains, which lift once the page has reflowed.
        let reflows = underCurtain && changesLayout(cards)
        present(content, cards: cards, at: date, holdingCurtains: reflows)
        Task { await refreshNotifications() }
        if reflows { try await Task.sleep(for: reflowDuration) }
    }

    /// Whether the new cards differ from those on screen, so the page may reflow (a card in, out or resized). The
    /// header is left out: it changes with the bell alone.
    private func changesLayout(_ cards: [HomeCardModel]) -> Bool {
        func body(_ cards: [HomeCardModel]) -> [HomeCardModel] {
            cards.filter { if case .header = $0 { false } else { true } }
        }
        return uiModel.content.map { body($0.cards) } != body(cards)
    }

    /// The cards read the whole catalog (a wine per axis, the map of tasted wines), so they are built away from the
    /// main actor, which only publishes them. Only Sendable values cross into the background task.
    private func buildCards(from model: HomeContentModel, at date: Date) async -> [HomeCardModel] {
        let builder = HomeCardsBuilder(calendar: calendar)
        return await Task.detached(priority: .userInitiated) {
            builder.build(from: model, now: date)
        }.value
    }

    /// One assignment: the new cards and the end of any loading reach the views together. `holdingCurtains` keeps the
    /// curtains up over the new cards, while the page reflows to them; the caller lifts them after.
    private func present(_ content: HomeLoadResultModel, cards: [HomeCardModel], at date: Date,
                         holdingCurtains: Bool = false) {
        presentedDay = date
        var content = content
        content.model.notifications = notifications(for: content.model)
        loaded = content
        let notice = uiModel.notice
        uiModel = HomeUIModel(
            content: HomeContentUIModel(cards: withHeader(cards, for: content.model),
                                         firstName: content.model.firstName, palateMap: content.model.palateMap),
            inviteLink: content.inviteLink, cellarWineKeys: content.model.cellarWineKeys,
            ratedVerdicts: content.model.ratedVerdicts, tasteHistory: uiModel.tasteHistory, isLoading: false,
            isRefreshingMatches: holdingCurtains && uiModel.isRefreshingMatches,
            isReloading: reloadPending || (holdingCurtains && uiModel.isReloading), notice: notice,
            notifications: content.model.notifications
        )
    }

    // MARK: Notifications (HOME-R04)

    public func refreshNotifications() async {
        guard let loadNotificationsUseCase else { return }
        if let notificationsTask { return await notificationsTask.value }
        let task = Task {
            let sources = await loadNotificationsUseCase.sources()
            // A notification opened while the read was out stays read.
            self.notificationSources = HomeNotificationSources(requests: sources.requests, wines: sources.wines,
                                                               read: sources.read.union(self.notificationSources.read))
            self.applyNotifications()
            self.notificationsReadAt = self.now()
        }
        notificationsTask = task
        await task.value
        notificationsTask = nil
    }

    public func openNotification(_ notification: AppNotification) async {
        let isNew = !notification.isRead
        if isNew {
            notificationSources.read.insert(notification.id)
            applyNotifications()
        }
        switch notification.kind {
        case .friendRequest: coordinator.openFriendRequests()
        case let .newFriend(friendID, _, _): coordinator.openFriend(friendID)
        case let .wineReceived(id, _, _): coordinator.openReceivedWine(id)
        case .mapMoved: coordinator.openMapHistory()
        case let .lessonWaiting(courseID, _, _): coordinator.openCourse(courseID)
        }
        if isNew { await loadNotificationsUseCase?.markRead(notification.id) }
    }

    private func notifications(for model: HomeContentModel) -> [AppNotification] {
        HomeNotificationsBuilder().build(from: model, sources: notificationSources, now: now())
    }

    /// The list and the bell's dot follow the sources, without reading the Home again.
    private func applyNotifications() {
        guard var result = loaded, let content = uiModel.content else { return }
        result.model.notifications = notifications(for: result.model)
        loaded = result
        // Only a change redraws the Home: the whole of it follows `uiModel`.
        if uiModel.notifications != result.model.notifications { uiModel.notifications = result.model.notifications }
        let cards = withHeader(content.cards, for: result.model)
        if cards != content.cards { uiModel.content?.cards = cards }
    }

    private func withHeader(_ cards: [HomeCardModel], for model: HomeContentModel) -> [HomeCardModel] {
        guard case .header = cards.first else { return cards }
        var cards = cards
        cards[0] = HomeCardsBuilder(calendar: calendar).header(model)
        return cards
    }

    public func openCourse(_ id: String) { coordinator.openCourse(id) }

    public func openLesson(_ suggestion: HomeLessonSuggestion) { coordinator.openLesson(suggestion) }

    public func openLearn(_ kind: CourseKind) { coordinator.openLearn(kind) }

    public func scan() { coordinator.scan() }
    public func openFriends() { coordinator.openFriends() }
    public func openFriendMatch(_ id: String) { coordinator.openFriendMatch(id) }
    public func openMapHistory() { coordinator.openMapHistory() }

    public func addToCellar(_ wine: Wine) async {
        guard !uiModel.cellarWineKeys.contains(wine.id) else { return }
        guard (try? await addWineToCellarUseCase.execute(wine)) != nil else { return }
        coordinator.wineAddedToCellar(wine.id)
        uiModel.cellarWineKeys.insert(wine.id)
        show(uiModel.resources.savedToCellarNotice(wine))
        // HOME-R23: a wine in the Cellar leaves "Wines for your palate".
        await refreshMatches()
    }

    /// The wine sheet opens the Cellar's new note with the wine already read, and the verdict it was rated with
    /// before, if any (CELLAR-R14a): the note is the only place a wine is rated.
    public func openCellarNote(for wine: Wine) {
        coordinator.openCellarNote(for: wine, ratedVerdict: uiModel.ratedVerdicts[wine.id])
    }

    public func openTastedWine(_ id: String) { coordinator.openCellarEntry(id) }

    private func show(_ notice: String) {
        noticeTask?.cancel()
        uiModel.notice = notice
        let duration = noticeDuration
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.uiModel.notice = nil
        }
    }

}
