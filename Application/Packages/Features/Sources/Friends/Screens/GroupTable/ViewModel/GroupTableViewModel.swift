import Combine
import Core
import CoreUI
import Foundation
import OSLog

/// The group table (FRI-R19): everyone's maps, the user's included, crossed into one table. As on a friend, the
/// dinner is set from its foot and opens in its own sheet (FRI-R15a), a bottle or a scanned wine opens Friend Wine,
/// read on every map at the table, to send to them all. Opening it keeps it as the last table (FRI-R17).
@MainActor
public final class GroupTableViewModel: GroupTableViewModelProtocol {
    public nonisolated let id: String
    @Published public private(set) var uiModel = GroupTableUIModel()

    private var bottles: [TableBottle]? { didSet { refresh() } }
    private var pendingWineReplacements = 0 { didSet { refresh() } }
    /// FRI-R15a: why each bottle goes with its dish, as the model on the phone wrote it.
    private var written: [String: String] = [:] { didSet { refresh() } }
    /// FRI-R15b: the table shown, once kept with "Save for later".
    private var savedTable: SavedTable? { didSet { refresh() } }
    private var isReadingsExpanded = false { didSet { refresh() } }
    private var isSharing = false { didSet { refresh() } }
    /// FRI-R13: "Set the perfect dinner" was tapped at least once.
    private var isTableSet = false { didSet { refresh() } }
    /// FRI-R15a: the table's sheet is open.
    private var isTableOpen = false { didSet { refresh() } }
    /// FRI-R13a: the dinner the user chose, and the one the bottles were built for.
    private var preferences = DinnerPreferences() { didSet { refresh() } }
    private var builtFor = DinnerPreferences() { didSet { refresh() } }
    /// The wine open in Friend Wine: a bottle of "Open this together" or one just scanned.
    private var openedWine: OpenedWine? { didSet { refresh() } }
    /// FRI-R11b: how far each wine's sending got, by wine.
    private var sending: [String: FriendWinePresentationBuilder.Sending] = [:] { didSet { refresh() } }
    /// The friends each wine already reached, so that sending again after a failure only sends to the rest.
    private var reached: [String: Set<String>] = [:]
    /// FRI-R12a: the label scanner, while it is open, and the wine it read, until it is gone.
    private var scanner: NewNoteViewModel? { didSet { refresh() } }
    private var scannedWine: Wine?
    /// CELLAR-R16c: the friends chosen in the scanner for the wine it read.
    private var scannedFor: [Friend] = []
    /// The wines the Cellar holds, read when a wine opens, and the one handed to the new note once Friend Wine is gone.
    private var cellarWineKeys: Set<String> = [] { didSet { refresh() } }
    private var wineForCellar: Wine?

    private enum OpenedWine {
        /// A bottle of "Open this together".
        case table(String)
        /// A wine just scanned, read on the maps of the friends chosen in the scanner (CELLAR-R16c): the table's, by
        /// default.
        case scanned(Wine, for: [Friend])
    }

    private let friends: [Friend]
    private let user: FriendsUser
    private let buildTable: any BuildTableUseCaseProtocol
    private let explainer: (any PairingExplaining)?
    private let savedTables: (any SavedTablesUseCaseProtocol)?
    private let lastTable: any LastTableUseCaseProtocol
    private let shareWine: any ShareWineUseCaseProtocol
    private let makeWineScan: ((@escaping (Wine) -> Void) -> NewNoteViewModel)?
    /// CELLAR-R16c: every friend, to choose in the scanner.
    private let allFriends: () -> [Friend]
    private let cellarWines: any CellarWinesUseCaseProtocol
    /// "Add to cellar" on a wine for the table: the app opens the Cellar's new note over it.
    private let onAddToCellar: (Wine) -> Void
    private let onClose: () -> Void
    private let logger = Logger(subsystem: "app.uvva", category: "friends")

    init(friends: [Friend], user: FriendsUser, buildTable: any BuildTableUseCaseProtocol,
         explainer: (any PairingExplaining)? = nil,
         savedTables: (any SavedTablesUseCaseProtocol)? = nil,
         lastTable: any LastTableUseCaseProtocol,
         shareWine: any ShareWineUseCaseProtocol = ShareWineUseCase(sharing: nil, wines: nil),
         makeWineScan: ((@escaping (Wine) -> Void) -> NewNoteViewModel)? = nil,
         allFriends: @escaping () -> [Friend] = { [] },
         cellarWines: any CellarWinesUseCaseProtocol = CellarWinesUseCase(cellar: nil),
         onAddToCellar: @escaping (Wine) -> Void = { _ in },
         onClose: @escaping () -> Void = {}) {
        id = friends.map(\.id).joined(separator: "+")
        self.friends = friends
        self.user = user
        self.buildTable = buildTable
        self.explainer = explainer
        self.savedTables = savedTables
        self.lastTable = lastTable
        self.shareWine = shareWine
        self.makeWineScan = makeWineScan
        self.allFriends = allFriends
        self.cellarWines = cellarWines
        self.onAddToCellar = onAddToCellar
        self.onClose = onClose
        refresh()
    }

    private var tableIDs: [String] { friends.map(\.id) }

    public func load() async {
        await lastTable.save(tableIDs)
        guard bottles == nil else { return }
        await buildBottles()
    }

    public func toggleReadings() { isReadingsExpanded.toggle() }

    // MARK: FRI-R13 · Set a table

    /// Builds the dinner chosen (again, if the choices changed since) and opens it in its sheet (FRI-R15a).
    public func setTable() async {
        isTableSet = true
        isTableOpen = true
        await lastTable.save(tableIDs)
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
            bottles = try await buildTable.execute(maps: [user.map] + friends.map(\.map), preferences: choice, excluding: keys)
        } catch {
            logger.error("Group table was not built: \(error.localizedDescription, privacy: .public)")
            bottles = []
        }
        builtFor = choice
        await explain(bottles, maps: [user.map] + friends.map(\.map))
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
        var table = SavedTableBuilder.table(friends: friends, guests: uiModel.guestsText, footer: uiModel.footerText,
                                            bottles: bottles, recipes: recipes)
        if let id { table.id = id }
        if let savedAt { table.savedAt = savedAt }
        return table
    }

    private func afterSaving() {}

    func cellarWineSaved(_ wineID: String) async {
        cellarWineKeys.insert(wineID)
        guard let current = bottles, current.contains(where: { $0.wine.id == wineID }) else { return }
        let maps = [user.map] + friends.map(\.map)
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

    // MARK: Friend Wine

    public func openTableWine(_ id: String) {
        openedWine = .table(id)
        readCellar()
    }

    public func closeWine() { openedWine = nil }

    /// "Add to cellar" on a wine for the table: Friend Wine closes, then the Cellar's new note opens.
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

    public func loadWineSendStatus(_ wineID: String) async {
        guard sending[wineID] == nil,
              let sent = await shareWine.sentRecipients(wineID: wineID, from: user.id,
                                                        to: recipients(of: wineID).map(\.id)),
              !Task.isCancelled, sending[wineID] == nil else { return }
        reached[wineID] = sent
        sending[wineID] = recipients(of: wineID).allSatisfy { sent.contains($0.id) } ? .sent : .idle
    }

    /// Sends the open wine to everyone at the table; a failure says so and lets it be sent again, to those it did
    /// not reach.
    public func sendWine() async {
        guard let wine = openedWine.flatMap(wine), let status = sending[wine.id],
              status == .idle || status == .failed else { return }
        sending[wine.id] = .sending
        var failed = false
        for friend in recipients(of: wine.id) where reached[wine.id, default: []].contains(friend.id) == false {
            do {
                try await shareWine.send(wine, from: user, to: friend.id)
                reached[wine.id, default: []].insert(friend.id)
            } catch {
                logger.error("Wine was not sent: \(error.localizedDescription, privacy: .public)")
                failed = true
            }
        }
        sending[wine.id] = failed ? .failed : .sent
    }

    private func wine(_ opened: OpenedWine) -> Wine? {
        switch opened {
        case let .table(id): bottles?.first { $0.wine.id == id }?.wine
        case let .scanned(wine, _): wine
        }
    }

    /// Who the open wine goes to: the friends chosen for a scanned one, everyone at the table otherwise.
    private func recipients(of wineID: String) -> [Friend] {
        if case let .scanned(wine, chosen)? = openedWine, wine.id == wineID, !chosen.isEmpty { return chosen }
        return friends
    }

    // MARK: FRI-R12a · Scan a wine

    /// The scanner opens with everyone at the table chosen; any friend can be added or taken out (CELLAR-R16c).
    public func scanWine() {
        guard let makeWineScan, scanner == nil else { return }
        let all = allFriends()
        let pool = all + friends.filter { member in !all.contains { $0.id == member.id } }
        let scan = makeWineScan { [weak self] wine in
            guard let self else { return }
            scannedWine = wine
            scannedFor = ScanCompanions.friends(scanner?.companionIDs ?? [], in: pool)
            scanner = nil
        }
        scan.offerCompanions(ScanCompanions.offer(pool, selected: friends), selected: tableIDs)
        scanner = scan
    }

    public func closeScanner() { scanner = nil }

    /// CELLAR-R16c: a wine read by the Home's scanner for these friends opens here, on their maps.
    public func openScanned(_ wine: Wine, for friends: [Friend]) {
        openedWine = .scanned(wine, for: friends)
        readCellar()
    }

    /// The scanner is gone: the wine it read opens in Friend Wine, against every map at the table.
    public func scannerDismissed() {
        guard let wine = scannedWine else { return }
        scannedWine = nil
        openedWine = .scanned(wine, for: scannedFor.isEmpty ? friends : scannedFor)
        scannedFor = []
        readCellar()
    }

    // MARK: FRI-R21 · Partilhar

    public func openShare() { isSharing = true }

    public func closeShare() { isSharing = false }

    public func close() { onClose() }

    private func refresh() {
        var model = uiModel
        let builder = GroupTablePresentationBuilder(userMap: user.map, userName: user.firstName, userPhoto: user.photo,
                                                    friends: friends, bottles: bottles, written: written,
                                                    resources: model.resources)
        builder.build(into: &model)
        if pendingWineReplacements > 0 { model.togetherWines = nil }
        model.friendWine = openedWine.flatMap { opened -> FriendWineUIModel? in
            // CELLAR-R16c: scanned for other friends than the table, it is read on their maps.
            if case let .scanned(wine, chosen) = opened, chosen.map(\.id) != tableIDs, !chosen.isEmpty {
                return ScanCompanions.friendWine(wine, for: chosen, userMap: user.map,
                                                 sending: sending[wine.id] ?? .checking,
                                                 isInCellar: cellarWineKeys.contains(wine.id))
            }
            return wine(opened).map {
                builder.friendWine($0, sending: sending[$0.id] ?? .checking, isInCellar: cellarWineKeys.contains($0.id))
            }
        }
        model.scanner = scanner
        model.canScan = makeWineScan != nil
        model.isReadingsExpanded = isReadingsExpanded
        model.isTableOpen = isTableOpen
        model.isTableSaved = savedTable != nil
        model.dinner = builder.dinner(preferences, now: Date(), isStale: isTableSet && preferences != builtFor)
        model.isSharing = isSharing && model.share != nil
        uiModel = model
    }
}
