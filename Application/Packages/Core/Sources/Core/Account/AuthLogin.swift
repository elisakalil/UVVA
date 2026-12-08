import Foundation

/// One way into the account: a provider and the user id it gives. An iCloud holds one UVVA account, so signing in
/// with another provider on it connects that login to the account already there (`Profile.linkedLogins`).
public struct AuthLogin: Hashable, Sendable {
    public var provider: AuthProvider
    public var userID: String

    public init(provider: AuthProvider, userID: String) {
        self.provider = provider
        self.userID = userID
    }
}

extension AuthIdentity {
    public var login: AuthLogin { AuthLogin(provider: provider, userID: userID) }
}
