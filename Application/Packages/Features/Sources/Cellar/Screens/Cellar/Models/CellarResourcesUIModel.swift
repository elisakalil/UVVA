import Foundation

struct CellarResourcesUIModel {
    var loadingText = String(localized: "Loading cellar", bundle: .module)
    var retryText = String(localized: "Try again", bundle: .module)
    var titleText = String(localized: "Your Cellar", bundle: .module)
    var addText = String(localized: "Scan a label", bundle: .module)
    var searchPromptText = String(localized: "Search your cellar", bundle: .module)
    var gridViewText = String(localized: "Grid view", bundle: .module)
    var listViewText = String(localized: "List view", bundle: .module)
    var clearText = String(localized: "Clear", bundle: .module)
    var clearFiltersText = String(localized: "Clear filters", bundle: .module)
    var emptyTitleText = String(localized: "Your cellar is empty", bundle: .module)
    var emptyBodyText = String(localized: "Tap + to photograph your first bottle and add it to your cellar.", bundle: .module)
    var noMatchesText = String(localized: "No bottles in your cellar match these filters.", bundle: .module)
    var noteSavedText = String(localized: "Saved to cellar", bundle: .module)
    var bannerTitleText = String(localized: "Every wine you rate moves your map", bundle: .module)
    var bannerBodyText = String(localized: "Bottles marked “Not yet” also stay in your cellar, so you can rate them once you taste them.", bundle: .module)
    var bannerCloseText = String(localized: "Close", bundle: .module)
    var searchHintText = String(localized: "Search by wine, grape, region or producer.", bundle: .module)
    var searchIcon = "magnifyingglass"
    var gridIcon = "square.grid.2x2"
    var listIcon = "line.3.horizontal"
    var chipIcon = "chevron.down"
    var checkIcon = "checkmark"
    var closeIcon = "xmark"

    func tag(_ tag: CellarTag) -> String {
        switch tag {
        case .yes: String(localized: "Yes", bundle: .module)
        case .maybe: String(localized: "Maybe", bundle: .module)
        case .no: String(localized: "No", bundle: .module)
        case .notYet: String(localized: "Not yet", bundle: .module)
        }
    }

    func facet(_ facet: CellarFacet) -> String {
        switch facet {
        case .tag: String(localized: "Tag", bundle: .module)
        case .match: String(localized: "Match", bundle: .module)
        case .type: String(localized: "Type", bundle: .module)
        case .grape: String(localized: "Grape", bundle: .module)
        case .region: String(localized: "Region", bundle: .module)
        case .producer: String(localized: "Producer", bundle: .module)
        case .vintage: String(localized: "Vintage", bundle: .module)
        }
    }

    /// "Any grape", under the options of a filter.
    func anyValue(_ facet: CellarFacet) -> String {
        switch facet {
        case .tag: String(localized: "Any tag", bundle: .module)
        case .match: String(localized: "Any match", bundle: .module)
        case .type: String(localized: "Any type", bundle: .module)
        case .grape: String(localized: "Any grape", bundle: .module)
        case .region: String(localized: "Any region", bundle: .module)
        case .producer: String(localized: "Any producer", bundle: .module)
        case .vintage: String(localized: "Any vintage", bundle: .module)
        }
    }

    /// "82% match", under the name of a wine.
    func match(_ percent: Int) -> String {
        String(localized: "\(percent)% match", bundle: .module)
    }

    /// A value of the Match filter.
    func matchBand(_ band: CellarMatch.Band) -> String {
        switch band {
        case .ninety: String(localized: "90–100%", bundle: .module)
        case .eighty: String(localized: "80–89%", bundle: .module)
        case .seventy: String(localized: "70–79%", bundle: .module)
        case .sixty: String(localized: "60–69%", bundle: .module)
        case .below: String(localized: "Below 60%", bundle: .module)
        }
    }

    func showBottles(_ count: Int) -> String {
        count == 1 ? String(localized: "Show 1 bottle", bundle: .module)
                   : String(localized: "Show \(count) bottles", bundle: .module)
    }

    func notesCount(_ count: Int) -> String {
        count == 1 ? String(localized: "1 wine", bundle: .module)
                   : String(localized: "\(count) wines", bundle: .module)
    }

    func noNotes(_ query: String) -> String {
        String(localized: "No wines for “\(query)”", bundle: .module)
    }

    /// Over the closest wines, when none holds the search as typed (CELLAR-R12).
    func closest(_ query: String) -> String {
        String(localized: "Closest to “\(query)”", bundle: .module)
    }
}
