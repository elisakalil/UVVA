import Core

@MainActor
protocol SavedTablesUseCaseProtocol {
    /// The tables kept with "Save for later" (FRI-R15b), the newest first; none when they can't be read.
    func load() async -> [SavedTable]
    /// False when the table could not be kept.
    func save(_ table: SavedTable) async -> Bool
    /// False when the table could not be taken away.
    func delete(_ id: String) async -> Bool
}
