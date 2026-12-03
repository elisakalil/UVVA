import Foundation

/// A table kept with "Save for later" (FRI-R15b): the menu as it was shown when saved, in the language it was shown
/// in, so it opens again the same however the friends' maps or the catalog change. Listed in You › Settings ›
/// Tables and on the friend's Compatibility.
public struct SavedTable: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    /// Everyone at the table but the user.
    public var friendIDs: [String]
    public var savedAt: Date
    /// "You & Beatriz", "The 4 of you".
    public var guests: String
    /// "Beatriz Damas", for the card's names.
    public var friendNames: [String]
    /// "Read from both palate maps · UVVA".
    public var footer: String
    public var courses: [Course]

    public init(id: String = UUID().uuidString, friendIDs: [String], savedAt: Date = .now, guests: String,
                friendNames: [String], footer: String, courses: [Course]) {
        self.id = id
        self.friendIDs = friendIDs
        self.savedAt = savedAt
        self.guests = guests
        self.friendNames = friendNames
        self.footer = footer
        self.courses = courses
    }

    /// A course: its wine and why, and how to make its dish.
    public struct Course: Codable, Equatable, Sendable {
        public var wineID: String
        /// "Starter".
        public var courseText: String
        public var wineName: String
        public var producer: String
        public var why: String
        public var grapes: [String]
        public var region: String
        public var dish: String
        public var dishWhy: String
        /// "Serves 4 · 15 min".
        public var servesText: String
        public var ingredients: [String]
        public var steps: [String]

        public init(wineID: String, courseText: String, wineName: String, producer: String, why: String,
                    grapes: [String], region: String, dish: String, dishWhy: String, servesText: String,
                    ingredients: [String], steps: [String]) {
            self.wineID = wineID
            self.courseText = courseText
            self.wineName = wineName
            self.producer = producer
            self.why = why
            self.grapes = grapes
            self.region = region
            self.dish = dish
            self.dishWhy = dishWhy
            self.servesText = servesText
            self.ingredients = ingredients
            self.steps = steps
        }
    }
}
