import Core
import Foundation

/// The new wines of the catalog, closest to the map first (HOME-R08a): wines in the Cellar, tasted or not, are left
/// out, and every card that suggests a wine reads this list.
///
/// Nothing here runs on the main actor but the hand-offs: the ranking of the 10,000 wines is read on the catalog's own
/// queue, and the Cellar's wines are taken out in a detached task.
@MainActor
struct RankWinesUseCase: RankWinesUseCaseProtocol {
    let catalog: any CatalogRepository

    func execute(for map: PalateMap, excluding cellarWineKeys: Set<String>) async throws -> [Wine] {
        // The whole catalog: an axis match can sit anywhere in the overall similarity ranking.
        let ranked = try await catalog.winesClosest(to: map, limit: .max)
        return await narrow(ranked, excluding: cellarWineKeys)
    }

    func narrow(_ ranked: [Wine], excluding cellarWineKeys: Set<String>) async -> [Wine] {
        guard !cellarWineKeys.isEmpty else { return ranked }
        return await Task.detached(priority: .userInitiated) {
            ranked.filter { !cellarWineKeys.contains($0.id) }
        }.value
    }
}
