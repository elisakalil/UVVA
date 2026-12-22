import Core
import Foundation

struct FriendProfileResourcesUIModel {
    var closeText = String(localized: "Close", bundle: .module)
    var closeIcon = "xmark"
    var readingByReadingText = String(localized: "Reading by reading", bundle: .module)
    var youText = String(localized: "You", bundle: .module)
    var pinButtonText = String(localized: "Pin to Home", bundle: .module)
    var unpinButtonText = String(localized: "Unpin from Home", bundle: .module)
    var dinner = DinnerResourcesUIModel()

    /// FRI-R12a: the scan pill under the friend: the wine is read for the two of them.
    var scanButtonText = String(localized: "Scan a wine for you two", bundle: .module)

    var removeText = String(localized: "Remove friend", bundle: .module)
    var cancelText = String(localized: "Cancel", bundle: .module)
    var noAgreementText = String(localized: "No axis lines up between you.", bundle: .module)
    var menuFooterText = String(localized: "Read from both palate maps · UVVA", bundle: .module)
    var table = TableResourcesUIModel()

    func tab(_ tab: FriendProfileTab) -> String {
        switch tab {
        case .map: String(localized: "Map", bundle: .module)
        case .compatibility: String(localized: "Compatibility", bundle: .module)
        }
    }

    /// FRI-R10a: the toast of the pin, and who left the Home when another friend was pinned.
    func pinnedNotice(_ name: String, replacing replaced: String?) -> String {
        if let replaced {
            String(localized: "\(name) now stays pinned to the Home, in place of \(replaced)", bundle: .module)
        } else {
            String(localized: "\(name) now stays pinned to the Home", bundle: .module)
        }
    }

    /// Unpinned, the match card goes back to the closest friend (HOME-R11).
    var unpinnedNotice = String(localized: "Unpinned. Your Home shows your best match again.", bundle: .module)

    /// FRI-R11, over the readings of the map's card, beside the pill that shows them.
    var axesText = String(localized: "Each axis", bundle: .module)

    /// FRI-R11d, the card under the map: the grapes of the wines the friend rated Yes or Maybe.
    func likedGrapesTitle(_ name: String) -> String { String(localized: "Grapes \(name) likes", bundle: .module) }

    /// FRI-R11d, under the grapes: the regions of those wines.
    func likedRegionsTitle(_ name: String) -> String {
        String(localized: "\(name) likes wines from this region", bundle: .module)
    }

    /// FRI-R11, over the second card of Map.
    func giftTitle(_ name: String) -> String { String(localized: "Picks for \(name)", bundle: .module) }
    /// Read out by VoiceOver while "Picks for Marina" is under the grape curtain.
    func giftLoading(_ name: String) -> String { String(localized: "Looking for picks for \(name)…", bundle: .module) }

    func matches(_ value: Int, _ name: String) -> String {
        String(localized: "\(value)% match with \(name)", bundle: .module)
    }

    /// "match with Marina" (pt-BR "de match com Marina"), beside the large percentage.
    func matchCaption(_ name: String) -> String {
        String(localized: "match with \(name)", bundle: .module)
    }

    /// "You & Marina", on the menu card.
    func guests(_ name: String) -> String { String(localized: "You & \(name)", bundle: .module) }

    /// How far apart the two readings of an axis are (FRI-R12, "Reading by reading").
    func verdict(_ spread: AxisSpread) -> String {
        switch spread {
        case .same: String(localized: "Same", bundle: .module)
        case .closest: String(localized: "Close", bundle: .module)
        case .someGive: String(localized: "Apart", bundle: .module)
        case .widest: String(localized: "Opposed", bundle: .module)
        }
    }

    /// FRI-R12: "You both like tannin in measure and dry wines."
    func bothLike(_ clauses: [String]) -> String {
        clauses.count > 1 ? String(localized: "You both like \(clauses[0]) and \(clauses[1]).", bundle: .module)
                          : String(localized: "You both like \(clauses[0]).", bundle: .module)
    }

    /// FRI-R12, nothing shared: "You split on oak: Gabriel likes pronounced oak…, and you like little oak."
    func split(_ axis: PalateAxis, name: String, theirs: String, mine: String) -> String {
        switch axis {
        case .acidity: String(localized: "You split on acidity: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .fruit: String(localized: "You split on fruit: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .body: String(localized: "You split on body: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .tannin: String(localized: "You split on tannin: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .sweetness: String(localized: "You split on sweetness: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .oak: String(localized: "You split on oak: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .spice: String(localized: "You split on spice: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        case .floral: String(localized: "You split on floral: \(name) likes \(theirs), and you like \(mine).", bundle: .module)
        }
    }

    func dinnerTitle(_ name: String) -> String {
        String(localized: "The perfect dinner for You & \(name)", bundle: .module)
    }

    func removeTitle(_ name: String) -> String { String(localized: "Remove \(name)?", bundle: .module) }

    func removeBody(_ name: String) -> String {
        String(localized: "\(name) won't be told. You can add each other again later.", bundle: .module)
    }
}
