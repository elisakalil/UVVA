import Core
import Foundation
import SwiftData

/// A table kept with "Save for later" (FRI-R15b). The menu as it was shown, in JSON, since it is only ever read
/// whole. CloudKit needs every attribute to have a default.
@Model
public final class SavedTableEntity {
    public var tableID = ""
    public var savedAt = Date.distantPast
    public var payload = Data()

    init(_ table: SavedTable) throws {
        tableID = table.id
        savedAt = table.savedAt
        payload = try JSONEncoder().encode(table)
    }

    var table: SavedTable? { try? JSONDecoder().decode(SavedTable.self, from: payload) }
}
