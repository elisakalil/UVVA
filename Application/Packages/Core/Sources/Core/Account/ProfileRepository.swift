import Foundation

/// Reads and writes the account in the Personal store.
public protocol ProfileRepository: Sendable {
    func currentProfile() async throws -> Profile?
    /// The profile of `authUserID`, waiting up to `timeout` for iCloud to bring it to a new device (ONB-R27).
    func profile(authUserID: String, waitingUpTo timeout: Duration) async throws -> Profile?
    /// Starts the session (ONB-R02a). Leaves the handle as it is: only `saveHandle` changes it.
    func save(_ profile: Profile) async throws
    /// The handle reserved for this account in the public database (YOU-R14b); nil takes it away.
    func saveHandle(_ handle: String?) async throws
    /// HOME-R33
    func markTourSeen(_ tour: String) async throws
    /// YOU-R27: removes the account and everything kept with it (profile, map, reminder).
    func deleteAccount() async throws
}

