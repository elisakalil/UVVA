import Foundation

/// Runs the sign-in sheet of the provider the person picked (ONB-R29).
public protocol Authenticating: Sendable {
    /// Nil when the person closed the sheet (ONB-R38).
    func signIn(with provider: AuthProvider) async throws -> AuthIdentity?
    /// False once the person took UVVA out of their Apple ID. Google cannot be asked without keeping its tokens,
    /// which UVVA does not keep, so a Google account stays signed in until the person signs out.
    func isStillAuthorized(_ userID: String, provider: AuthProvider) async -> Bool
}
