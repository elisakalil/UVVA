import Core

@MainActor
protocol RankWinesUseCaseProtocol {
    /// The whole catalog ranked on `map`, without the wines in the Cellar (HOME-R08a).
    func execute(for map: PalateMap, excluding cellarWineKeys: Set<String>) async throws -> [Wine]
    /// A list from `execute` once more wines went to the Cellar: they leave it. Nothing is ranked again.
    func narrow(_ ranked: [Wine], excluding cellarWineKeys: Set<String>) async -> [Wine]
}
