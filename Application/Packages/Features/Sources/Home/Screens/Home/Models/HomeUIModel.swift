import Core
import Foundation

/// Complete observable presentation of Home. Domain loading remains in its use case.
public struct HomeUIModel {
    var content: HomeContentUIModel?
    var inviteLink: URL?
    var cellarWineKeys: Set<String> = []
    /// HOME-R24: the verdict of each wine rated since the Quiz.
    var ratedVerdicts: [String: Verdict] = [:]
    /// The wines the user rated, read when the wine sheet opens; nil until then.
    var tasteHistory: TasteHistory?
    var isLoading = true
    /// What follows the map is being read again on a map that moved (HOME-R10c): the page reflows gently to the
    /// new cards.
    var isRefreshingMatches = false
    /// The whole Home is being read again after a new note (the matches, the map and the rest): every card shows its curtain until the new cards are in.
    var isReloading = false
    /// The line shown for a few seconds after saving or rating a wine (HOME-R24, R28).
    var notice: String?
    /// HOME-R04: what the bell lists, newest first.
    var notifications: [AppNotification] = []
    var inviteMessage = String(localized: "Map your taste in wine with me on UVVA.", bundle: .module)
    var resources = HomeResourcesUIModel()
}
