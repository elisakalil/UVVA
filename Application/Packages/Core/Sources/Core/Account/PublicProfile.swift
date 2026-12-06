import Foundation

/// What other people can see of an account (ARCHITECTURE §3.2): the name and, when public, the map with the
/// grapes and regions of the wines rated Yes or Maybe, and the profile photo.
public struct PublicProfile: Equatable, Sendable {
    public var id: String
    public var firstName: String
    /// Nil when the map is not public.
    public var map: PalateMap?
    public var hasMap: Bool
    /// FRI-R11: empty when the map is not public.
    public var liked: LikedOrigins
    /// The profile photo (YOU-R14), the 512 px JPEG kept on the device; nil without one. Shown like the name.
    public var photo: Data?
    /// The handle, without the `@` (YOU-R14b); nil before one is reserved.
    public var handle: String?

    public init(id: String, firstName: String, map: PalateMap?, hasMap: Bool, liked: LikedOrigins = LikedOrigins(),
                photo: Data? = nil, handle: String? = nil) {
        self.id = id
        self.firstName = firstName
        self.map = map
        self.hasMap = hasMap
        self.liked = liked
        self.photo = photo
        self.handle = handle
    }
}
