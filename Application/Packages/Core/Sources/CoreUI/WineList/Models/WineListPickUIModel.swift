import Foundation

/// A wine on the list, as the suggestions show it (WINELIST-R07): its name, what it is, its price, its match, why it
/// sits where it does, a word when it stands out, and what the reading found of it.
struct WineListPickUIModel: Identifiable, Equatable {
    var id: String
    /// The wine as the list prints it.
    var name: String
    /// The grape and the place, "Alvarinho · Vinho Verde"; under the name while the wine is not in focus.
    var detail: String
    var price: String?
    /// "87% match": at the top right of the card, in place of the price.
    var match: String
    var isOverBudget: Bool
    /// "Order this" on the first, "Similar, cheaper" or "Different style" against it; nil for the others.
    var label: String?
    /// Why it is here, in a sentence or two: "Alvarinho is usually fruity and fresh, the way you like it."
    var reason: String
    /// What the reading found of it, each in a pill at the foot of the card: its type, grapes, region, country,
    /// vintage and price.
    var facts: [String] = []
}
