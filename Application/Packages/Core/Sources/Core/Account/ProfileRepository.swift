import Foundation

/// Reads and writes the account in the Personal store.
public protocol ProfileRepository: Sendable {
    func currentProfile() async throws -> Profile?
    /// ONB-R27: the account on this device, which `login` opens. An iCloud holds one UVVA account, so a login it
    /// does not know yet is connected to it, without asking. Nil when the device has no account (yet).
    func account(signingInWith login: AuthLogin) async throws -> Profile?
    /// Starts the session (ONB-R02a). Leaves the handle as it is: only `saveHandle` changes it.
    func save(_ profile: Profile) async throws
    /// The handle reserved for this account in the public database (YOU-R14b); nil takes it away.
    func saveHandle(_ handle: String?) async throws
    /// HOME-R33
    func markTourSeen(_ tour: String) async throws
    /// YOU-R27: removes the account and everything kept with it (profile, map, reminder).
    func deleteAccount() async throws
}

