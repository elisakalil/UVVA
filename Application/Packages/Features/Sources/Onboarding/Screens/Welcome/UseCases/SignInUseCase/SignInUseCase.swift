import Core
import Foundation

@MainActor
struct SignInUseCase: SignInUseCaseProtocol {
    let auth: any Authenticating

    func execute(with provider: AuthProvider) async throws -> AuthIdentity? {
        try await auth.signIn(with: provider)
    }
}
