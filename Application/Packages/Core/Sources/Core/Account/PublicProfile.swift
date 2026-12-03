import Foundation

/// What other people can see of an account (ARCHITECTURE §3.2): the name and, when public, the map with the
/// grapes and regions of the wines rated Yes.
public struct PublicProfile: Equatable, Sendable {
    public var id: String
    public var firstName: String
    /// Nil when the map is not public.
    public var map: PalateMap?
    public var hasMap: Bool
    /// FRI-R11: empty when the map is not public.
    public var liked: LikedOrigins

    public init(id: String, firstName: String, map: PalateMap?, hasMap: Bool, liked: LikedOrigins = LikedOrigins()) {
        self.id = id
        self.firstName = firstName
        self.map = map
        self.hasMap = hasMap
        self.liked = liked
    }
}
