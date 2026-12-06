import Core
import Foundation

@MainActor
struct SavePhotoUseCase: SavePhotoUseCaseProtocol {
    let saveProfile: any SaveProfileUseCaseProtocol

    /// `nil` removes the photo: the profile goes back to the figure over the vineyard (YOU-R14a). Friends see the
    /// photo with the name, so it goes to the public profile too, with the map it already shows.
    func execute(_ jpeg: Data?, profile: Profile, map: PalateMap?) async throws -> Profile {
        var updated = profile
        updated.photo = jpeg
        return try await saveProfile.execute(updated, map: map, publish: true)
    }
}
