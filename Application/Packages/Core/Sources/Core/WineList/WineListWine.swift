import Foundation

/// A wine of the list, as printed, and the wine UVVA takes it to be (WINELIST-R05): the catalog's, or one made from
/// what the list says, with its map estimated from the wines most like it.
public struct WineListWine: Identifiable, Equatable, Sendable {
    public var entry: WineListEntry
    public var wine: Wine
    /// The catalog has it; otherwise its map is an estimate.
    public var isKnown: Bool

    public var id: String { "\(entry.section ?? "")|\(entry.position)|\(entry.name)" }

    /// What UVVA goes by for this wine (WINELIST-R07): the catalog's, or what the list says of it.
    public var basis: WineListBasis {
        if isKnown { return .known }
        let hasPlace = wine.appellation != nil || wine.region != nil
        switch (!wine.grapes.isEmpty, hasPlace) {
        case (true, true): return .grapeAndPlace
        case (true, false): return .grape
        case (false, true): return .place
        case (false, false): return .typeOnly
        }
    }

    public init(entry: WineListEntry, wine: Wine, isKnown: Bool) {
        self.entry = entry
        self.wine = wine
        self.isKnown = isKnown
    }
}

/// How much UVVA knows of a wine of the list (WINELIST-R07), said instead of a match: a menu prints a name, a
/// producer, the type, and the grape only now and then.
public enum WineListBasis: Int, Comparable, Sendable {
    /// Only its type: nothing to suggest it by.
    case typeOnly
    /// Its region, from the list.
    case place
    /// Its grape, from the list.
    case grape
    /// Its grape and its region, from the list.
    case grapeAndPlace
    /// The catalog has it.
    case known

    /// The tier the ranking orders by: the catalog and the grape alike, then the region, then the type alone.
    public var tier: Int {
        switch self {
        case .known, .grapeAndPlace, .grape: 2
        case .place: 1
        case .typeOnly: 0
        }
    }

    /// Enough to suggest the wine by.
    public var isSuggestable: Bool { self != .typeOnly }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}
