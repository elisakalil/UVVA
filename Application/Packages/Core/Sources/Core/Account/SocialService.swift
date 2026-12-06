import Foundation

/// The public side of friends (ARCHITECTURE §3.2, §4.4).
public protocol SocialService: Sendable {
    /// Publishes the contact key of a phone. False when another account already holds it (ONB-R07a).
    func publishContactKey(phone: String, userID: String) async throws -> Bool
    /// The accounts behind these phones (E.164), keyed by phone.
    func accounts(forPhones phones: [String]) async throws -> [String: PublicProfile]
    /// Creates the request `<from>-<to>`. Accepting a request is sending one back (PLANO-FRIENDS §2).
    func sendFriendRequest(from: String, to: String) async throws
    /// Requests made to this user.
    func friendRequests(to userID: String) async throws -> [FriendRequestRecord]
    /// Requests made by this user.
    func friendRequests(from userID: String) async throws -> [FriendRequestRecord]
    /// Takes back a request: cancelling it (D11) or removing a friend (D4). One already gone counts as deleted.
    func deleteFriendRequest(from: String, to: String) async throws
    /// The public profiles of these accounts, keyed by id. Accounts that no longer exist are left out.
    func profiles(ids: [String]) async throws -> [String: PublicProfile]
    func publish(_ profile: PublicProfile) async throws
    /// Takes a phone's contact key back, when the number changes or is removed (YOU-R15).
    func removeContactKey(phone: String) async throws
    /// YOU-R14b: reserves `handle` (normalized) for `userID`. True when it is theirs now: it was free, or it was
    /// already theirs, a handle they let go included. False when another account holds it.
    func claimHandle(_ handle: String, userID: String) async throws -> Bool
    /// YOU-R14b: lets a handle go. Nobody finds the account by it any more, but it stays with `userID` for
    /// `Handle.cooldown`, until `removeHandles(of:releasedBefore:)` frees it for others.
    func releaseHandle(_ handle: String, userID: String) async throws
    /// FRI-R07c: the account that holds `handle` (normalized); nil when none does, or it was let go.
    func account(forHandle handle: String) async throws -> PublicProfile?
    /// Frees for others the handles `userID` let go before `date`.
    func removeHandles(of userID: String, releasedBefore date: Date) async throws
    /// YOU-R27: removes the public profile, the contact key, the handles and the friend requests the account made.
    func deleteAccount(userID: String, phone: String?) async throws
}
