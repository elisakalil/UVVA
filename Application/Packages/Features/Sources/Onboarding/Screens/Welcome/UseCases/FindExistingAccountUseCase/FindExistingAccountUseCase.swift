import Core
import Foundation

/// ONB-R27b: asks iCloud directly whether the account exists, then waits for SwiftData to bring its profile (and
/// its map, when iCloud has one) to the phone. The sign-up only opens when iCloud says there is no account.
/// An iCloud holds one UVVA account: a login it does not know yet (Google on an account made with Apple) is
/// connected to that account, without asking.
@MainActor
struct FindExistingAccountUseCase: FindExistingAccountUseCaseProtocol {
    let profiles: any ProfileRepository
    let maps: any PalateMapRepository
    let cloud: any AccountCloudLookup
    /// How long the data found in iCloud may take to reach the phone.
    let restoreTimeout: Duration
    var pollInterval = Duration.milliseconds(500)

    func execute(login: AuthLogin, onFoundInICloud: () -> Void) async -> AccountLookUp {
        // Signed out on this phone: the account is still here, with its map.
        let local = await localAccount(login: login)
        if let local, local.hasMap { return .found(local) }

        let remote: CloudAccount?
        do {
            remote = try await cloud.account()
        } catch {
            if let local { return .found(local) }
            return .unreachable
        }
        // Not in iCloud yet but on the phone: an account made here whose upload has not finished.
        guard let remote else { return local.map(AccountLookUp.found) ?? .notFound }

        onFoundInICloud()
        let deadline = ContinuousClock.now.advanced(by: restoreTimeout)
        while true {
            // A profile without the map iCloud has would send the user to make a second one in the Quiz.
            if let account = await localAccount(login: login), account.hasMap || !remote.hasMap {
                return .found(account)
            }
            guard ContinuousClock.now < deadline else { return .stillArriving }
            do { try await Task.sleep(for: pollInterval) } catch { return .stillArriving }
        }
    }

    private func localAccount(login: AuthLogin) async -> ExistingOnboardingAccount? {
        guard let profile = try? await profiles.account(signingInWith: login) else { return nil }
        let hasMap = ((try? await maps.currentMap()) ?? nil) != nil
        return ExistingOnboardingAccount(profile: profile, hasMap: hasMap)
    }
}
