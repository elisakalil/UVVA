import Core
import Foundation

// The Friends use cases with their analytics (PLANO-ANALYTICS §5.3): each one tracks what it did and passes the
// call on, so the view models stay as they are.

/// FRI-R13, R13a, R18: a table set (the first dinner, with the default choices) or a dinner made again.
@MainActor
struct TrackedBuildTable: BuildTableUseCaseProtocol {
    let base: any BuildTableUseCaseProtocol
    let analytics: any Analytics

    func execute(maps: [PalateMap], preferences: DinnerPreferences,
                 excluding wineIDs: Set<String>) async throws -> [TableBottle] {
        let bottles = try await base.execute(maps: maps, preferences: preferences, excluding: wineIDs)
        let kind: AnalyticsEvent.TableKind = maps.count > 2 ? .group : .two
        analytics.track(preferences == DinnerPreferences() ? .tableCreated(kind, size: maps.count)
                                                            : .dinnerGenerated(kind))
        return bottles
    }

    func replaceCellarWines(in bottles: [TableBottle], maps: [PalateMap], preferences: DinnerPreferences,
                            excluding wineIDs: Set<String>) async throws -> [TableBottle] {
        try await base.replaceCellarWines(in: bottles, maps: maps, preferences: preferences, excluding: wineIDs)
    }

    func wines(for map: PalateMap, limit: Int) async throws -> [Wine] {
        try await base.wines(for: map, limit: limit)
    }
}

/// FRI-R11b: a wine sent to a friend.
@MainActor
struct TrackedShareWine: ShareWineUseCaseProtocol {
    let base: any ShareWineUseCaseProtocol
    let analytics: any Analytics

    var isAvailable: Bool { base.isAvailable }

    func send(_ wine: Wine, from user: FriendsUser, to friendID: String) async throws {
        try await base.send(wine, from: user, to: friendID)
        analytics.track(.wineSentToFriend())
    }

    func sentRecipients(wineID: String, from userID: String, to friendIDs: [String]) async -> Set<String>? {
        await base.sentRecipients(wineID: wineID, from: userID, to: friendIDs)
    }

    func received(userID: String) async -> [ReceivedWine] { await base.received(userID: userID) }

    func received(id: String) async -> ReceivedWine? { await base.received(id: id) }
}

/// FRI-R15b: a table kept with "Save for later".
@MainActor
struct TrackedSavedTables: SavedTablesUseCaseProtocol {
    let base: any SavedTablesUseCaseProtocol
    let analytics: any Analytics

    func load() async -> [SavedTable] { await base.load() }

    func save(_ table: SavedTable) async -> Bool {
        let saved = await base.save(table)
        if saved { analytics.track(.tableSaved()) }
        return saved
    }

    func delete(_ id: String) async -> Bool { await base.delete(id) }
}
