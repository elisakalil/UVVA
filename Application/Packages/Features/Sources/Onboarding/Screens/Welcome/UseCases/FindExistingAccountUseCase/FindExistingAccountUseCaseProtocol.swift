import Core
import Foundation

/// How the look-up for the account after the sign-in ended (ONB-R27, R27b).
enum AccountLookUp {
    case found(ExistingOnboardingAccount)
    /// The user's iCloud has no account: the sign-up starts.
    case notFound
    /// iCloud could not be reached, so it is not known whether the account exists.
    case unreachable
    /// The account is in iCloud but did not reach the phone in time.
    case stillArriving
}

@MainActor
protocol FindExistingAccountUseCaseProtocol {
    /// `onFoundInICloud` runs when iCloud has the account and the phone starts waiting for its data.
    func execute(login: AuthLogin, onFoundInICloud: () -> Void) async -> AccountLookUp
}
