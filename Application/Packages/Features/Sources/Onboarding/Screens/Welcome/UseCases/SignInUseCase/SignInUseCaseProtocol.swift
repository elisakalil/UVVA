import Core
import Foundation

@MainActor
protocol SignInUseCaseProtocol {
    func execute(with provider: AuthProvider) async throws -> AuthIdentity?
}
