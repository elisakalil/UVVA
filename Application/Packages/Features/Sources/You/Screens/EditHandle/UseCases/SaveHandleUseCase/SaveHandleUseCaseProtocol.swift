import Core
import Foundation

@MainActor
protocol SaveHandleUseCaseProtocol {
    /// Throws `HandleRegistry.ChangeError` when the handle is not valid or another account holds it.
    func execute(_ handle: String, map: PalateMap?) async throws -> Profile
}
