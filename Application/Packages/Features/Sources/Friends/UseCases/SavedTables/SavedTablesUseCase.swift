import Core
import Foundation
import OSLog

/// FRI-R15b: "Save for later" keeps the table as it was shown; You › Settings › Tables and the friend's
/// Compatibility list it.
@MainActor
struct SavedTablesUseCase: SavedTablesUseCaseProtocol {
    let friends: any FriendsRepository
    private let logger = Logger(subsystem: "app.uvva", category: "friends")

    init(friends: any FriendsRepository) {
        self.friends = friends
    }

    func load() async -> [SavedTable] {
        do {
            return try await friends.savedTables()
        } catch {
            logger.error("Saved tables were not read: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }

    func save(_ table: SavedTable) async -> Bool {
        do {
            try await friends.saveTable(table)
            return true
        } catch {
            logger.error("Table was not saved: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func delete(_ id: String) async -> Bool {
        do {
            try await friends.deleteTable(id)
            return true
        } catch {
            logger.error("Table was not deleted: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
