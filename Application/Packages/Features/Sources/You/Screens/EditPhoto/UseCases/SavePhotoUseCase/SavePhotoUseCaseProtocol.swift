import Core
import Foundation

@MainActor
protocol SavePhotoUseCaseProtocol {
    func execute(_ jpeg: Data?, profile: Profile, map: PalateMap?) async throws -> Profile
}
