import Core
import Foundation

/// What one photo of the list gave (WINELIST-R03).
struct WineListPage: Equatable {
    var wines: [WineListWine]
    var currency: String?
    /// False when the photo is not a wine list at all (WINELIST-R04a): a menu without wines, a document.
    var isWineList = true
}
