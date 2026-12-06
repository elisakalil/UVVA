import Foundation

/// What the Friends tab keeps in the Personal store (ARCHITECTURE §2.1). Friendship itself lives in the public
/// database (`SocialService`); the friends here are a cache, so the tab opens without network.
public protocol FriendsRepository: Sendable {
    /// The cached friends, by name.
    func friends() async throws -> [Friend]
    /// Replaces the cache after a refresh: friends not in the list are removed.
    func replaceFriends(_ friends: [Friend]) async throws

    /// Ids whose request the user declined. Kept here only, so the sender is not told (FRI-R08a).
    func declinedRequests() async throws -> Set<String>
    func decline(_ userID: String) async throws

    /// Ids taken out of Quick add with `×`; they are not suggested again (FRI-R09, D4).
    func dismissedSuggestions() async throws -> Set<String>
    func dismissSuggestion(_ userID: String) async throws

    /// Contacts invited from the contacts list who are not on UVVA yet (ONB-R37a, FRI-R04b).
    func invitedContacts() async throws -> [InvitedContact]
    func saveInvite(_ invite: InvitedContact) async throws
    /// They joined UVVA: from then on they are a suggestion, a request or a friend.
    func removeInvites(_ contactIDs: Set<String>) async throws

    /// The friends at the last table opened (FRI-R17); the table is worked out again when opened.
    func lastTable() async throws -> [String]?
    func saveLastTable(_ friendIDs: [String]) async throws

    /// The friend pinned to the Home's match card (FRI-R10a), if any: one at most.
    func pinnedFriend() async throws -> String?
    /// Pins the friend in place of any other; nil leaves none pinned.
    func pinFriend(_ friendID: String?) async throws

    /// The tables kept with "Save for later" (FRI-R15b), the newest first.
    func savedTables() async throws -> [SavedTable]
    func saveTable(_ table: SavedTable) async throws
    /// Takes a kept table away, with every copy of it that came back by sync.
    func deleteTable(_ id: String) async throws
}
