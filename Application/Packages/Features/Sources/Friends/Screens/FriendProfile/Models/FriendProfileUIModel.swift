import CoreUI
import Foundation

public struct FriendProfileUIModel {
    var tab: FriendProfileTab = .compatibility
    var name = ""
    /// "Marina": the legend and "Reading by reading" name her by her first name.
    var firstName = ""
    var signature = ""
    /// Their profile photo, over the name; nil without one.
    var photo: Data?
    /// "@marina", under the name; nil before they have one.
    var handleText: String?
    var compatibilityText = ""

    // FRI-R11 · Map
    var friendChart: [Double] = []
    var strongAxes: Set<Int> = []
    var caption = ""
    var readings: [FriendReadingUIModel] = []
    /// FRI-R11d, the card under the map's: "Grapes Marina likes" and "Marina likes wines from this region", from the
    /// wines she rated Yes or Maybe; each part only when it has a name, and no card when neither has.
    var likedGrapesTitle = ""
    var likedGrapes: [String] = []
    var likedRegionsTitle = ""
    var likedRegions: [String] = []
    /// "Picks for Marina", over the second panel.
    var giftTitle = ""
    /// Nil while they are looked up; empty when the catalog has none.
    var giftWines: [WineCardRowUIModel]?
    /// Friend Wine over the Map, when a wine is open.
    var friendWine: FriendWineUIModel?
    /// FRI-R12a: the label scanner, while it is open; `canScan` when the app gave one.
    var scanner: NewNoteViewModel?
    var canScan = false
    /// FRI-R10a: the pin beside `+`, shown when the app keeps one; on for the friend pinned to the Home.
    var canPin = false
    var isPinned = false
    /// The toast at the top: what the pin did.
    var notice: String?

    // FRI-R12 · Compatibility
    var matchTitle = ""
    /// "match with Marina", beside `compatibilityText` in large.
    var matchCaption = ""
    var userChart: [Double] = []
    var overlapPhrase = ""
    var compareRows: [FriendCompareRowUIModel] = []

    // FRI-R13, R15 · Set a table
    /// FRI-R15a: "Set the perfect dinner" opens the table in a sheet: the menu, how to make it, how to share it.
    var isTableOpen = false
    /// FRI-R15b: the table shown was kept with "Save for later".
    var isTableSaved = false
    /// FRI-R13a: the choices of the dinner.
    var dinner = DinnerUIModel()
    var dinnerTitle = ""
    /// "You & Marina", on the menu card.
    var guestsText = ""
    /// Nil while the bottles are worked out.
    var bottles: [TableBottleUIModel]?
    /// FRI-R12 "Open this together": the same bottles as rows of the wine card; nil while they are worked out.
    var togetherWines: [WineCardRowUIModel]?
    /// The dish of each course and how to make it; nil while the bottles are worked out.
    var recipes: [TableRecipeUIModel]?
    /// Nil until the bottles are there (FRI-R21).
    var share: TableShareUIModel?
    var isSharing = false
    /// FRI-R15b: the tables kept with this friend, the newest first, and the one open read only.
    var savedTables: [SavedTableRowUIModel] = []
    var openedSavedTable: SavedTableSheetUIModel?

    var isConfirmingRemoval = false
    var removeTitle = ""
    var removeBody = ""
    var resources = FriendProfileResourcesUIModel()
}
