import Core
import Foundation

/// The map, its ratings and the Cellar's wines: everything the match cards and the map of tasted wines follow, short
/// of the catalog.
@MainActor
struct LoadPalateStateUseCase: LoadPalateStateUseCaseProtocol {
    let maps: any PalateMapRepository
    let cellar: any CellarRepository

    func execute() async throws -> PalateStateModel {
        guard let map = try await maps.currentMap() else { throw PreparationError.missingMap }
        let history = try await maps.history()
        let cellarWineKeys = try await cellar.wineKeys()
        // HOME-R06: a failed read leaves the map of tasted wines empty rather than the whole Home unread.
        let tasted = ((try? await cellar.entrySummaries()) ?? []).filter { $0.verdict != nil }
        return PalateStateModel(
            palateMap: map,
            ratedVerdicts: Rating.verdicts(in: history),
            lastRating: Rating.last(in: history),
            cellarWineKeys: cellarWineKeys,
            tasted: tasted)
    }

    enum PreparationError: LocalizedError {
        case missingMap

        var errorDescription: String? { "Your palate map could not be loaded." }
    }
}
