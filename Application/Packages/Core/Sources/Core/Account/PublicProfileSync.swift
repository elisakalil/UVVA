import Foundation

/// Keeps the public profile (ARCHITECTURE §3.2) the same as the device. Each phone reads a match from its own map, read
/// on the device, and the friend's as published (FRI-R01a, R04, R12): a stale record makes one pair read two matches.
public struct PublicProfileSync: Sendable {
    let social: any SocialService

    public init(social: any SocialService) {
        self.social = social
    }

    /// After every change to the map or the profile: written without reading first.
    public func publish(_ profile: Profile, map: PalateMap?, liked: LikedOrigins) async throws {
        try await social.publish(PublicProfile(profile, map: map, liked: liked))
    }

    /// At launch: written again only when the record differs from the device, after a change that did not publish
    /// or a publish that failed (offline, no iCloud). True when it wrote.
    @discardableResult
    public func publishIfStale(_ profile: Profile, map: PalateMap?, liked: LikedOrigins) async throws -> Bool {
        let expected = PublicProfile(profile, map: map, liked: liked)
        guard try await social.profiles(ids: [profile.id])[profile.id] != expected else { return false }
        try await social.publish(expected)
        return true
    }
}

public extension PublicProfile {
    /// What friends see of `profile`: the name, the handle and the photo and, only when the map is public, the map and
    /// what was rated Yes.
    init(_ profile: Profile, map: PalateMap?, liked: LikedOrigins) {
        self.init(id: profile.id, firstName: profile.firstName, map: profile.mapIsPublic ? map : nil, hasMap: map != nil,
                  liked: profile.mapIsPublic && map != nil ? liked : LikedOrigins(), photo: profile.photo,
                  handle: profile.handle)
    }
}
