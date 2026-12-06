import Foundation

@MainActor
protocol FindByHandleUseCaseProtocol {
    /// The account behind the handle, with a map (FRI-R01), other than the user; nil when there is none.
    func execute(_ handle: String, userID: String) async throws -> HandleMatch?
}
