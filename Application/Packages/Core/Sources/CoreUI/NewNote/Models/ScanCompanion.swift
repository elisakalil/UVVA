import Foundation

/// CELLAR-R16c: someone the scanned wine can be read for, besides the user: a friend, by id, with the name and photo
/// the scanner shows.
public struct ScanCompanion: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var photo: Data?

    public init(id: String, name: String, photo: Data? = nil) {
        self.id = id
        self.name = name
        self.photo = photo
    }
}

/// A friend in the scanner's "For" row and in its list (CELLAR-R16c).
struct NewNoteCompanionUIModel: Identifiable, Equatable {
    var id: String
    var name: String
    /// "MA" from "Marina Alves", when there is no photo.
    var initials: String
    var photo: Data?
    var isSelected: Bool
}
