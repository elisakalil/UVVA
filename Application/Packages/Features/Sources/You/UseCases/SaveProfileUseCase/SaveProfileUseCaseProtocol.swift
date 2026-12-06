import Core
import Foundation

@MainActor
protocol SaveProfileUseCaseProtocol {
    /// Returns the profile as stored, with what only the store writes (the handle).
    @discardableResult
    func execute(_ profile: Profile, map: PalateMap?, publish: Bool) async throws -> Profile
}
