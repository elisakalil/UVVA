import Foundation

/// A friend in the list (FRI-R04): name, their @handle under it, compatibility.
struct FriendRowUIModel: Identifiable, Equatable {
    var id: String
    var name: String
    /// "@marina"; nil for a friend who has not published a handle.
    var handleText: String?
    var compatibilityText: String
    var photo: Data?
}
