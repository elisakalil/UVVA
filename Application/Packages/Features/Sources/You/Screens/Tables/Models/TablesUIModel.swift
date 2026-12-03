import DesignSystem
import Foundation

/// Tables (FRI-R15b): the tables kept with "Save for later", newest first.
public struct TablesUIModel {
    var rows: [TableRowUIModel] = []
    var tablesText = String(localized: "Tables", bundle: .module)
}

/// A kept table as a thumbnail, like a certificate (YOU-R23).
struct TableRowUIModel: Identifiable, Equatable {
    var id: String
    var card: SavedTableCardModel
}
