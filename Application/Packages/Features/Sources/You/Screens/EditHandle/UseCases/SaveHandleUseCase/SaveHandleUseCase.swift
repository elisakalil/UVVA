import Core
import Foundation

/// YOU-R14b: the new handle is reserved in the public database, kept on the device, then shown to friends with the
/// rest of the public profile.
@MainActor
struct SaveHandleUseCase: SaveHandleUseCaseProtocol {
    let registry: HandleRegistry
    let profiles: any ProfileRepository
    let saveProfile: any SaveProfileUseCaseProtocol

    func execute(_ handle: String, map: PalateMap?) async throws -> Profile {
        try await registry.change(to: handle)
        guard let stored = try await profiles.currentProfile() else { throw HandleRegistry.ChangeError.noAccount }
        return try await saveProfile.execute(stored, map: map, publish: true)
    }
}
