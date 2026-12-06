import Core
import Foundation

@MainActor
struct SaveProfileUseCase: SaveProfileUseCaseProtocol {
    let profiles: any ProfileRepository
    let social: any SocialService
    /// FRI-R11: the wines rated Yes, whose grapes and regions friends see with the map.
    let cellar: (any CellarRepository)?

    @discardableResult
    func execute(_ profile: Profile, map: PalateMap?, publish: Bool) async throws -> Profile {
        try await profiles.save(profile)
        // The handle is written apart (YOU-R14b): the stored profile carries it, the copy edited here may not.
        let profile = try await profiles.currentProfile() ?? profile
        guard publish else { return profile }
        let social = social
        let cellar = cellar
        Task.detached {
            let liked = LikedOrigins(entries: (try? await cellar?.entrySummaries()) ?? [])
            try? await PublicProfileSync(social: social).publish(profile, map: map, liked: liked)
        }
        return profile
    }
}
