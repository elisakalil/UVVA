import Core

/// The sign-in of each provider (ONB-R29). Apple and Google give separate accounts (D12).
struct AccountAuth: Authenticating {
    private let apple = AppleAuthProvider()
    private let google = GoogleAuthProvider()

    func signIn(with provider: AuthProvider) async throws -> AuthIdentity? {
        switch provider {
        case .apple: try await apple.signIn()
        case .google: try await google.signIn()
        }
    }

    func isStillAuthorized(_ userID: String, provider: AuthProvider) async -> Bool {
        switch provider {
        case .apple: await apple.isStillAuthorized(userID)
        case .google: true
        }
    }
}
