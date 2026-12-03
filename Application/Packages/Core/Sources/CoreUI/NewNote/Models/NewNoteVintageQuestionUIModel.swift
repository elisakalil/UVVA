import Foundation

/// CELLAR-R13d: the Cellar has the wine read in another vintage. "Your cellar already has Ponto Forte 2022. Is it
/// the same wine?": Yes opens that note, "No, it's 2024" keeps this one new.
struct NewNoteVintageQuestionUIModel: Equatable {
    var text: String
    var sameText: String
    var otherText: String
}
