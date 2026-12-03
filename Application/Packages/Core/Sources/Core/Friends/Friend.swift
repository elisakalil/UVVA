import Foundation

/// A friend: both sides asked (FRI-R08a, R08b), so both see each other's map. Every friend has one (FRI-R01).
/// The compatibility is not kept here: it depends on the user's map and comes from `TableMatch` (Match).
public struct Friend: Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var map: PalateMap
    /// When the second request was made, that is, when the two became friends.
    public var addedAt: Date
    /// FRI-R11: the grapes and regions of the wines they rated Yes, as published.
    public var liked: LikedOrigins

    public init(id: String, name: String, map: PalateMap, addedAt: Date, liked: LikedOrigins = LikedOrigins()) {
        self.id = id
        self.name = name
        self.map = map
        self.addedAt = addedAt
        self.liked = liked
    }
}
