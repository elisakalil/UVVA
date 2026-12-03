import Foundation

/// A bottle of a table (FRI-R12 "Open this together", FRI-R15 the menu): the course, the wine, the axis and why,
/// and the dish.
struct TableBottleUIModel: Identifiable, Equatable {
    var id: String
    var courseText: String
    var wineName: String
    var producer: String
    /// "Tannin": the reading the bottle stands for at the table.
    var axisText: String
    /// FRI-R15a "Selected wines": why it was picked, from what the table likes (FRI-R12, R19) and what it does with
    /// the dish.
    var why: String
    var dishTitle: String
    /// "Firm": how strong the wine is on `axisText` (QUIZ-R05).
    var levelText = ""
    /// FRI-R15a "Selected wines", in chips at the foot: the grapes, then the region.
    var grapes: [String] = []
    var region = ""
}
