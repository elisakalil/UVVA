import Foundation

/// Writes why each wine of a table was picked, with the model on the phone (Foundation Models, iOS 26), in one
/// sentence for someone new to wine (FRI-R15a "Selected wines"). The app picks what the sentence says, from the same
/// readings the table was chosen by: the model only puts it into words, in the phone's language.
public protocol PairingExplaining: Sendable {
    /// One sentence for each pairing, in order; nil for one the model could not write well, and all nil where there
    /// is no model, so the app's own sentence (`PairingBrief.fallback`) stays.
    func explain(_ pairings: [PairingBrief]) async -> [String?]
}

/// What the sentence of one course says, already in the app's language.
public struct PairingBrief: Equatable, Sendable {
    /// "3 Castas Red".
    public var wineName: String
    /// "Starter".
    public var courseText: String
    public var dish: String
    /// How the wine is, as the guests' palates ask for it: "fresh", "full-bodied".
    public var palate: String
    /// What in the wine meets the dish: "fresh acidity", "ripe fruit".
    public var note: String
    /// Two or three ingredients of the dish that carry it: "watermelon", "feta", "Aleppo pepper".
    public var ingredients: [String]
    /// The sentence the app writes itself from the same facts.
    public var fallback: String
    /// The course's place at the table (0, 1, 2…), so each sentence opens its own way.
    public var index: Int

    public init(wineName: String, courseText: String, dish: String, palate: String, note: String,
                ingredients: [String], fallback: String, index: Int) {
        self.wineName = wineName
        self.courseText = courseText
        self.dish = dish
        self.palate = palate
        self.note = note
        self.ingredients = ingredients
        self.fallback = fallback
        self.index = index
    }
}
