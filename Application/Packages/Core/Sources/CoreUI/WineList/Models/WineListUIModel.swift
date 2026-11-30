import Foundation

public struct WineListUIModel {
    var step = WineListStep.checkingCamera

    // MARK: Camera (WINELIST-R03)
    /// A page is being read.
    var isReading = false
    /// The page held still while it is read.
    var readingPhoto: Data?
    var pagesRead = 0
    var wineCount = 0
    var captureTitle = ""
    var captureBody = ""
    /// The last page gave no wine.
    var pageMessage: String?

    // MARK: What's on the table? (WINELIST-R06)
    var wineCountText = ""
    var dishes: [WineListChipUIModel] = []
    /// The options behind each question's "+" (WINELIST-R06), not chosen yet.
    var moreDishes: [WineListChipUIModel] = []
    /// The budget's slider: the list's prices, rounded; nil without two prices.
    var priceRange: ClosedRange<Double>?
    /// The limit chosen; nil is no limit.
    var budget: Double?
    /// A price in the list's currency, or the phone's.
    var priceText: (Double) -> String = { String(Int($0)) }
    var budgets: [WineListChipUIModel] = []
    /// The kinds of wine on the list; empty with only one.
    var types: [WineListChipUIModel] = []
    var people: [WineListChipUIModel] = []

    // MARK: The suggestions (WINELIST-R07)
    /// Every wine on the list, the one to order first, then the similar cheaper one and the different one, then the
    /// rest.
    var wines: [WineListPickUIModel] = []
    /// None of the wines is within the budget: the best of the rest shows, with this said.
    var budgetNote: String?

    var errorText: String?
    var resources = WineListResourcesUIModel()
}
