import Core
import Foundation
import Match

/// FRI-R14: the bottles come from `TableMatch.tableBottles`, over the whole catalog on the device, off the main thread.
@MainActor
struct BuildTableUseCase: BuildTableUseCaseProtocol {
    let catalog: any CatalogRepository
    var now: () -> Date = Date.init

    func execute(maps: [PalateMap], preferences: DinnerPreferences,
                 excluding wineIDs: Set<String>) async throws -> [TableBottle] {
        let wines = try await catalog.winesClosest(to: TableMatch.crossed(maps), limit: .max)
            .filter { !wineIDs.contains($0.id) }
        // FRI-R13a: only the dishes that fit the dinner chosen.
        let recipes = preferences.recipes(from: try await catalog.recipes(), on: now())
        let courses = preferences.courses
        return await Task.detached(priority: .userInitiated) {
            TableMatch.tableBottles(maps, wines: wines, recipes: recipes, courses: courses)
        }.value
    }

    func replaceCellarWines(in bottles: [TableBottle], maps: [PalateMap], preferences: DinnerPreferences,
                           excluding wineIDs: Set<String>) async throws -> [TableBottle] {
        guard bottles.contains(where: { wineIDs.contains($0.wine.id) }) else { return bottles }
        let unavailable = wineIDs.union(bottles.map { $0.wine.id })
        let candidates = try await catalog.winesClosest(to: TableMatch.crossed(maps), limit: .max)
            .filter { !unavailable.contains($0.id) }
        let recipes = preferences.recipes(from: try await catalog.recipes(), on: now())
        return await Task.detached(priority: .userInitiated) { () -> [TableBottle] in
            var available = candidates
            return bottles.compactMap { bottle in
                guard wineIDs.contains(bottle.wine.id) else { return bottle }
                let course = [bottle.course]
                let replacement = TableMatch.tableBottles(maps, wines: available, recipes: [bottle.recipe],
                                                          courses: course).first
                    ?? TableMatch.tableBottles(maps, wines: available, recipes: recipes, courses: course).first
                if let replacement { available.removeAll { $0.id == replacement.wine.id } }
                return replacement
            }
        }.value
    }

    func wines(for map: PalateMap, limit: Int) async throws -> [Wine] {
        try await catalog.winesClosest(to: map, limit: limit)
    }
}
