import Foundation
import Testing
@testable import Core

/// FRI-R01a: the public profile follows the device, so a pair of friends reads the same match on both phones.
struct PublicProfileSyncTests {
    let profile = Profile(id: "elisa", authProvider: .apple, authUserID: "a", firstName: "Elisa", phone: nil)
    let map = PalateMap([.floral: 6, .oak: 5])
    let none = LikedOrigins()
    let liked = LikedOrigins(grapes: ["Riesling"], regions: ["Mosel"])

    @Test func FRI_R01a_publish_writesTheNameAndTheMap() async throws {
        let social = SocialSpy()
        try await PublicProfileSync(social: social).publish(profile, map: map, liked: none)
        #expect(await social.published == [PublicProfile(id: "elisa", firstName: "Elisa", map: map, hasMap: true)])
    }

    @Test func FRI_R01a_privateMap_isNotPublished() async throws {
        let social = SocialSpy()
        var hidden = profile
        hidden.mapIsPublic = false
        try await PublicProfileSync(social: social).publish(hidden, map: map, liked: liked)
        #expect(await social.published == [PublicProfile(id: "elisa", firstName: "Elisa", map: nil, hasMap: true)])
    }

    @Test func FRI_R01a_atLaunch_staleMap_isPublishedAgain() async throws {
        let social = SocialSpy(stored: PublicProfile(profile, map: PalateMap([.floral: 4]), liked: none))
        let wrote = try await PublicProfileSync(social: social).publishIfStale(profile, map: map, liked: none)
        #expect(wrote)
        #expect(await social.published == [PublicProfile(profile, map: map, liked: none)])
    }

    @Test func FRI_R01a_atLaunch_missingRecord_isPublished() async throws {
        let social = SocialSpy()
        #expect(try await PublicProfileSync(social: social).publishIfStale(profile, map: map, liked: none))
        #expect(await social.published.count == 1)
    }

    @Test func FRI_R01a_atLaunch_sameMap_isNotWritten() async throws {
        let social = SocialSpy(stored: PublicProfile(profile, map: map, liked: none))
        #expect(try await PublicProfileSync(social: social).publishIfStale(profile, map: map, liked: none) == false)
        #expect(await social.published.isEmpty)
    }

    @Test func FRI_R11_publish_writesTheGrapesAndRegionsRatedYes() async throws {
        let social = SocialSpy()
        try await PublicProfileSync(social: social).publish(profile, map: map, liked: liked)
        #expect(await social.published.first?.liked == liked)
    }

    @Test func FRI_R11_privateMap_hidesTheGrapesAndRegions() async throws {
        let social = SocialSpy()
        var hidden = profile
        hidden.mapIsPublic = false
        try await PublicProfileSync(social: social).publish(hidden, map: map, liked: liked)
        #expect(await social.published.first?.liked == LikedOrigins())
    }

    @Test func FRI_R11_atLaunch_newYes_isPublishedAgain() async throws {
        let social = SocialSpy(stored: PublicProfile(profile, map: map, liked: none))
        #expect(try await PublicProfileSync(social: social).publishIfStale(profile, map: map, liked: liked))
        #expect(await social.published.first?.liked == liked)
    }

    /// As CloudKit keeps it: the values go through JSON and come back equal.
    @Test func FRI_R01a_mapThroughJSON_readsTheSame() throws {
        let odd = PalateMap([.floral: 6.123456789, .acidity: 1.0 / 3, .tannin: 7.7])
        let data = try JSONEncoder().encode(odd.values)
        #expect(PalateMap(try JSONDecoder().decode([PalateAxis: Double].self, from: data)) == odd)
    }
}

private actor SocialSpy: SocialService {
    var stored: PublicProfile?
    private(set) var published: [PublicProfile] = []

    init(stored: PublicProfile? = nil) { self.stored = stored }

    func profiles(ids: [String]) async throws -> [String: PublicProfile] {
        stored.map { [$0.id: $0] } ?? [:]
    }

    func publish(_ profile: PublicProfile) async throws {
        published.append(profile)
        stored = profile
    }

    func publishContactKey(phone: String, userID: String) async throws -> Bool { true }
    func accounts(forPhones phones: [String]) async throws -> [String: PublicProfile] { [:] }
    func sendFriendRequest(from: String, to: String) async throws {}
    func friendRequests(to userID: String) async throws -> [FriendRequestRecord] { [] }
    func friendRequests(from userID: String) async throws -> [FriendRequestRecord] { [] }
    func deleteFriendRequest(from: String, to: String) async throws {}
    func removeContactKey(phone: String) async throws {}
    func deleteAccount(userID: String, phone: String?) async throws {}
}
