import Combine
import Core
import CoreUI
import Foundation
import OSLog

/// A friend (FRIENDS.md §5): Compatibility and Map, with the table for two set from the foot of Compatibility, in its
/// own sheet (FRI-R15a). Setting it keeps it as the last table (FRI-R17).
@MainActor
public final class FriendProfileViewModel: FriendProfileViewModelProtocol {
    public nonisolated let id: String
    @Published public private(set) var uiModel = FriendProfileUIModel()

    private var tab: FriendProfileTab { didSet { refresh() } }
    /// FRI-R13: "Set the perfect dinner" was tapped at least once.
    private var isTableSet: Bool { didSet { refresh() } }
    /// FRI-R15a: the table's sheet is open.
    private var isTableOpen = false { didSet { refresh() } }
    /// FRI-R13a: the dinner the user chose, and the one the bottles were built for.
    private var preferences = DinnerPreferences() { didSet { refresh() } }
    private var builtFor = DinnerPreferences() { didSet { refresh() } }
    private var bottles: [TableBottle]? { didSet { refresh() } }
    private var pendingWineReplacements = 0 { didSet { refresh() } }
    /// FRI-R15a: why each bottle goes with its dish, as the model on the phone wrote it.
    private var written: [String: String] = [:] { didSet { refresh() } }
    /// FRI-R15b: the table shown, once kept with "Save for later".
    private var savedTable: SavedTable? { didSet { refresh() } }
    /// FRI-R15b: every kept table, and the one open read only.
    private var kept: [SavedTable] = [] { didSet { refresh() } }
    private var openedSavedID: String? { didSet { refresh() } }
    private var giftWines: [Wine]? { didSet { refresh() } }
    private var isConfirmingRemoval = false { didSet { refresh() } }
    /// FRI-R10a: this friend is the one pinned to the Home's match card.
    private var isPinned = false { didSet { refresh() } }
    /// The toast at the top, cleared after a few seconds.
    private var notice: String? { didSet { refresh() } }
    private var noticeTask: Task<Void, Never>?
    private var isSharing = false { didSet { refresh() } }
    /// The wine open in Friend Wine: one of the friend's Map (FRI-R11a) or one just scanned (FRI-R12a).
    private var openedWine: OpenedWine? { didSet { refresh() } }
    /// FRI-R11b: how far each wine's sending got, by wine.
    private var sending: [String: FriendWinePresentationBuilder.Sending] = [:] { didSet { refresh() } }
    /// FRI-R12a: the label scanner, while it is open, and the wine it read, until it is gone.
    private var scanner: NewNoteViewModel? { didSet { refresh() } }
    private var scannedWine: Wine?
    /// CELLAR-R16c: the friends chosen in the scanner for the wine it read.
    private var scannedFor: [Friend] = []
    /// FRI-R11b: the friends each wine already reached, so that sending again after a failure only sends to the rest.
    private var reached: [String: Set<String>] = [:]
    /// The wines the Cellar holds, read when a wine opens, and the one handed to the new note once Friend Wine is gone.
    private var cellarWineKeys: Set<String> = [] { didSet { refresh() } }
    private var wineForCellar: Wine?

    private enum OpenedWine {
        /// A wine of "Picks for [name]", read on the friend's map.
        case gift(String)
        /// A bottle of "Open this together", read on both maps.
        case table(String)
        /// A wine just scanned, read on the maps of the friends chosen in the scanner (CELLAR-R16c): this friend's,
        /// by default.
        case scanned(Wine, for: [Friend])
    }

    private let friend: Friend
    private let user: FriendsUser
    private let buildTable: any BuildTableUseCaseProtocol
    private let explainer: (any PairingExplaining)?
    private let savedTables: (any SavedTablesUseCaseProtocol)?
    private let lastTable: any LastTableUseCaseProtocol
    private let removeFriend: any RemoveFriendUseCaseProtocol
    private let shareWine: any ShareWineUseCaseProtocol
    private let makeWineScan: ((@escaping (Wine) -> Void) -> NewNoteViewModel)?
    /// CELLAR-R16c: every friend, to choose in the scanner.
    private let allFriends: () -> [Friend]
    private let cellarWines: any CellarWinesUseCaseProtocol
    private let pinnedFriend: (any PinnedFriendUseCaseProtocol)?
    /// FRI-R10a: the pin moved, so the Home's match card follows it.
    private let onPinChange: () -> Void
    /// How long a toast stays; injected so tests need not wait for it.
    private let noticeDuration: Duration
    /// "Add to cellar" on a wine for the two: the app opens the Cellar's new note over the friend.
    private let onAddToCellar: (Wine) -> Void
    private let onRemoved: (String) -> Void
    private let onClose: () -> Void
    private let logger = Logger(subsystem: "app.uvva", category: "friends")

    /// `setsTable`: opened as the last table (HOME-R11), on Compatibility with the dinner already set.
    init(friend: Friend, user: FriendsUser, tab: FriendProfileTab = .compatibility, setsTable: Bool = false,
         buildTable: any BuildTableUseCaseProtocol,
         explainer: (any PairingExplaining)? = nil,
         savedTables: (any SavedTablesUseCaseProtocol)? = nil, lastTable: any LastTableUseCaseProtocol,
         removeFriend: any RemoveFriendUseCaseProtocol,
         shareWine: any ShareWineUseCaseProtocol = ShareWineUseCase(sharing: nil, wines: nil),
         makeWineScan: ((@escaping (Wine) -> Void) -> NewNoteViewModel)? = nil,
         allFriends: @escaping () -> [Friend] = { [] },
         cellarWines: any CellarWinesUseCaseProtocol = CellarWinesUseCase(cellar: nil),
         pinnedFriend: (any PinnedFriendUseCaseProtocol)? = nil, onPinChange: @escaping () -> Void = {},
         noticeDuration: Duration = .seconds(3),
         onAddToCellar: @escaping (Wine) -> Void = { _ in },
         onRemoved: @escaping (String) -> Void = { _ in }, onClose: @escaping () -> Void = {}) {
        id = friend.id
        self.friend = friend
        self.user = user
        self.tab = setsTable ? .compatibility : tab
        isTableSet = setsTable
        // Opened as the last table: its sheet opens over Compatibility.
        isTableOpen = setsTable
        self.buildTable = buildTable
        self.explainer = explainer
        self.savedTables = savedTables
        self.lastTable = lastTable
        self.removeFriend = removeFriend
        self.shareWine = shareWine
        self.makeWineScan = makeWineScan
        self.allFriends = allFriends
        self.cellarWines = cellarWines
        self.pinnedFriend = pinnedFriend
        self.onPinChange = onPinChange
        self.noticeDuration = noticeDuration
        self.onAddToCellar = onAddToCellar
        self.onRemoved = onRemoved
        self.onClose = onClose
        refresh()
    }

    /// How many bottles "Picks for [name]" shows (FRI-R11).
    static let giftLimit = 3

    public func load() async {
        if isTableSet { await lastTable.save([friend.id]) }
        if let savedTables { kept = await savedTables.load() }
        if let pinnedFriend { isPinned = await pinnedFriend.load() == friend.id }
        if giftWines == nil {
            do {
                giftWines = try await buildTable.wines(for: friend.map, limit: Self.giftLimit)
            } catch {
                logger.error("Gift wines were not found: \(error.localizedDescription, privacy: .public)")
                giftWines = []
            }
        }
        guard bottles == nil else { return }
        await buildBottles()
    }

    public func selectTab(_ tab: FriendProfileTab) {
        self.tab = tab
    }

    // MARK: FRI-R13 · Set a table

    /// Builds the dinner chosen (again, if the choices changed since) and opens it in its sheet (FRI-R15a).
    public func setTable() async {
        isTableSet = true
        isTableOpen = true
        await lastTable.save([friend.id])
        guard preferences != builtFor || bottles == nil else { return }
        await buildBottles()
    }

    public func closeTable() {
        isTableOpen = false
        isSharing = false
    }

    // MARK: FRI-R13a · The dinner chosen

    public func toggleCourse(_ course: TableCourse) { preferences.toggle(course) }

    public func pickFood(_ food: DinnerPreferences.Food) { preferences.food = food }

    public func toggleInSeason() { preferences.inSeason.toggle() }

    public func pickTime(_ time: DinnerPreferences.Time) { preferences.time = time }

    private func buildBottles() async {
        let choice = preferences
        bottles = nil
        written = [:]
        savedTable = nil
        do {
            let keys = await cellarWines.wineKeys()
            cellarWineKeys = keys
            bottles = try await buildTable.execute(maps: [user.map, friend.map], preferences: choice, excluding: keys)
        } catch {
            logger.error("Table was not built: \(error.localizedDescription, privacy: .public)")
            bottles = []
        }
        builtFor = choice
        await explain(bottles, maps: [user.map, friend.map])
    }

    /// FRI-R15a: the model on the phone puts why each wine was picked in words of its own. The app's own sentence
    /// shows until it has, and stays where it can't.
    private func explain(_ built: [TableBottle]?, maps: [PalateMap]) async {
        guard let explainer, let built, !built.isEmpty else { return }
        let briefs = TableBottlesBuilder(resources: uiModel.resources.table).briefs(built, maps: maps)
        let sentences = await explainer.explain(briefs)
        // The table was built again while the model wrote: these sentences are for the one before.
        guard bottles == built else { return }
        var written = self.written
        for (bottle, sentence) in zip(built, sentences) {
            if let sentence { written[TableBottlesBuilder.key(bottle)] = sentence }
        }
        self.written = written
        await saveAgainIfKept()
    }

    // MARK: FRI-R15b · Save for later

    /// Keeps the table as it is shown: its bottles with why each was picked, and how to make each dish.
    public func saveTable() async {
        guard let savedTables, let table = tableToSave(id: savedTable?.id, savedAt: savedTable?.savedAt) else { return }
        guard await savedTables.save(table) else { return }
        savedTable = table
        afterSaving()
    }

    /// The model on the phone wrote why the bottles were picked after the table was kept: the kept one says it too.
    private func saveAgainIfKept() async {
        guard let savedTables, let kept = savedTable,
              let table = tableToSave(id: kept.id, savedAt: kept.savedAt), table != kept else { return }
        if await savedTables.save(table) { savedTable = table; afterSaving() }
    }

    private func tableToSave(id: String?, savedAt: Date?) -> SavedTable? {
        guard let bottles = uiModel.bottles, let recipes = uiModel.recipes, !bottles.isEmpty else { return nil }
        var table = SavedTableBuilder.table(friends: [friend], guests: uiModel.guestsText,
                                            footer: uiModel.resources.menuFooterText, bottles: bottles, recipes: recipes)
        if let id { table.id = id }
        if let savedAt { table.savedAt = savedAt }
        return table
    }

    private func afterSaving() {
        guard let savedTable else { return }
        kept = [savedTable] + kept.filter { $0.id != savedTable.id }
    }

    public func openSavedTable(_ id: String) { openedSavedID = id }

    public func closeSavedTable() { openedSavedID = nil }

    /// The table open read only leaves "Saved dinners"; if it is the one shown in the table's sheet, "Save for later"
    /// comes back there.
    public func deleteSavedTable() async {
        guard let savedTables, let id = openedSavedID, await savedTables.delete(id) else { return }
        openedSavedID = nil
        kept.removeAll { $0.id == id }
        if savedTable?.id == id { savedTable = nil }
    }

    func cellarWineSaved(_ wineID: String) async {
        cellarWineKeys.insert(wineID)
        guard let current = bottles, current.contains(where: { $0.wine.id == wineID }) else { return }
        let maps = [user.map, friend.map]
        let choice = builtFor
        let updated: [TableBottle]
        do {
            pendingWineReplacements += 1
            defer { pendingWineReplacements -= 1 }
            let owned = await cellarWines.wineKeys().union([wineID])
            updated = try await buildTable.replaceCellarWines(in: current, maps: maps,
                                                             preferences: choice, excluding: owned)
            guard bottles == current, builtFor == choice else { return }
            cellarWineKeys.formUnion(owned)
            savedTable = nil
            bottles = updated
        } catch {
            logger.error("Cellar wine could not be replaced: \(error.localizedDescription, privacy: .public)")
            return
        }
        await explain(updated, maps: maps)
    }

    // MARK: FRI-R11a · Friend Wine

    public func openWine(_ id: String) { openedWine = .gift(id) }

    public func openTableWine(_ id: String) {
        openedWine = .table(id)
        readCellar()
    }

    public func closeWine() { openedWine = nil }

    // MARK: Add to cellar

    /// "Add to cellar" on a wine for the two: Friend Wine closes, then the Cellar's new note opens.
    public func addWineToCellar() {
        wineForCellar = openedWine.flatMap(wine)
        openedWine = nil
    }

    public func wineDismissed() {
        guard let wine = wineForCellar else { return }
        wineForCellar = nil
        onAddToCellar(wine)
    }

    /// The Cellar may have changed since the last wine (a note saved from here): read again as each wine opens.
    private func readCellar() {
        Task { cellarWineKeys = await cellarWines.wineKeys() }
    }

    // MARK: FRI-R11b · Send to [name]

    public func loadWineSendStatus(_ wineID: String) async {
        let recipients = recipients(of: wineID)
        guard sending[wineID] == nil,
              let sent = await shareWine.sentRecipients(wineID: wineID, from: user.id, to: recipients.map(\.id)),
              !Task.isCancelled, sending[wineID] == nil else { return }
        reached[wineID] = sent
        sending[wineID] = recipients.allSatisfy { sent.contains($0.id) } ? .sent : .idle
    }

    /// Sends the open wine to the friend, or to the friends chosen for a scanned one (CELLAR-R16c); a failure says so
    /// and lets it be sent again, to those it did not reach.
    public func sendWine() async {
        guard let wine = openedWine.flatMap(wine), let status = sending[wine.id],
              status == .idle || status == .failed else { return }
        sending[wine.id] = .sending
        var failed = false
        for recipient in recipients(of: wine.id) where reached[wine.id, default: []].contains(recipient.id) == false {
            do {
                try await shareWine.send(wine, from: user, to: recipient.id)
                reached[wine.id, default: []].insert(recipient.id)
            } catch {
                logger.error("Wine was not sent: \(error.localizedDescription, privacy: .public)")
                failed = true
            }
        }
        sending[wine.id] = failed ? .failed : .sent
    }

    /// Who the open wine goes to: the friends chosen for a scanned one, this friend otherwise.
    private func recipients(of wineID: String) -> [Friend] {
        if case let .scanned(wine, friends)? = openedWine, wine.id == wineID, !friends.isEmpty { return friends }
        return [friend]
    }

    private func wine(_ opened: OpenedWine) -> Wine? {
        switch opened {
        case let .gift(id): giftWines?.first { $0.id == id }
        case let .table(id): bottles?.first { $0.wine.id == id }?.wine
        case let .scanned(wine, _): wine
        }
    }

    // MARK: FRI-R12a · Scan a wine

    /// The scanner opens with this friend chosen; any friend can be added (CELLAR-R16c).
    public func scanWine() {
        guard let makeWineScan, scanner == nil else { return }
        let pool = companionPool
        let scan = makeWineScan { [weak self] wine in
            guard let self else { return }
            scannedWine = wine
            scannedFor = ScanCompanions.friends(scanner?.companionIDs ?? [], in: pool)
            scanner = nil
        }
        scan.offerCompanions(ScanCompanions.offer(pool, selected: [friend]), selected: [friend.id])
        scanner = scan
    }

    /// Every friend, this one included.
    private var companionPool: [Friend] {
        let all = allFriends()
        return all.contains { $0.id == friend.id } ? all : [friend] + all
    }

    public func closeScanner() { scanner = nil }

    /// CELLAR-R16c: a wine read by the Home's scanner for these friends opens here, on their maps.
    public func openScanned(_ wine: Wine, for friends: [Friend]) {
        openedWine = .scanned(wine, for: friends)
        readCellar()
    }

    /// The scanner is gone: the wine it read opens in Friend Wine, against the two maps.
    public func scannerDismissed() {
        guard let wine = scannedWine else { return }
        scannedWine = nil
        openedWine = .scanned(wine, for: scannedFor.isEmpty ? [friend] : scannedFor)
        scannedFor = []
        readCellar()
    }

    // MARK: FRI-R10a · Pin to the Home

    /// Pins the friend to the Home's match card, in place of any other, or unpins them; a toast says which.
    public func togglePin() async {
        guard let pinnedFriend else { return }
        let pins = !isPinned
        do {
            let replaced = try await pinnedFriend.pin(pins ? friend.id : nil)
            isPinned = pins
            let resources = uiModel.resources
            show(pins ? resources.pinnedNotice(friend.name, replacing: replaced) : resources.unpinnedNotice)
            onPinChange()
        } catch {
            logger.error("Pin was not kept: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func show(_ text: String) {
        noticeTask?.cancel()
        notice = text
        let duration = noticeDuration
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    // MARK: D4 · Remover

    public func askToRemove() { isConfirmingRemoval = true }

    public func cancelRemoval() { isConfirmingRemoval = false }

    public func confirmRemoval() async {
        isConfirmingRemoval = false
        do {
            try await removeFriend.execute(userID: user.id, friendID: friend.id)
            onRemoved(friend.id)
        } catch {
            logger.error("Friend was not removed: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: FRI-R21 · Partilhar

    public func openShare() { isSharing = true }

    public func closeShare() { isSharing = false }

    public func close() { onClose() }

    private func refresh() {
        var model = uiModel
        let builder = FriendProfilePresentationBuilder(friend: friend, userMap: user.map, userName: user.firstName,
                                                       bottles: bottles, written: written, giftWines: giftWines,
                                                       resources: model.resources)
        builder.build(into: &model)
        if pendingWineReplacements > 0 { model.togetherWines = nil }
        model.friendWine = openedWine.flatMap { opened in
            // CELLAR-R16c: scanned for other friends than this one alone, it is read on their maps.
            if case let .scanned(wine, friends) = opened, friends.map(\.id) != [friend.id], !friends.isEmpty {
                return ScanCompanions.friendWine(wine, for: friends, userMap: user.map,
                                                 sending: sending[wine.id] ?? .checking,
                                                 isInCellar: cellarWineKeys.contains(wine.id))
            }
            return wine(opened).map { wine in
                let isForBoth = if case .gift = opened { false } else { true }
                return builder.friendWine(wine, isForBoth: isForBoth, sending: sending[wine.id] ?? .checking,
                                          isInCellar: cellarWineKeys.contains(wine.id))
            }
        }
        model.scanner = scanner
        model.canScan = makeWineScan != nil
        model.tab = tab
        model.isTableOpen = isTableOpen
        model.isTableSaved = savedTable != nil
        model.savedTables = kept.filter { $0.friendIDs == [friend.id] }
            .map { SavedTableRowUIModel(id: $0.id, card: SavedTableBuilder.card($0)) }
        model.openedSavedTable = openedSavedID.flatMap { id in kept.first { $0.id == id } }.map(SavedTableBuilder.sheet)
        model.dinner = builder.dinner(preferences, now: Date(), isStale: isTableSet && preferences != builtFor)
        model.isConfirmingRemoval = isConfirmingRemoval
        model.canPin = pinnedFriend != nil
        model.isPinned = isPinned
        model.notice = notice
        model.isSharing = isSharing && model.share != nil
        uiModel = model
    }
}
