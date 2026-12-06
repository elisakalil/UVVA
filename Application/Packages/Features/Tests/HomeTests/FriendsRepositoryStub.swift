import Core
import Foundation

/// The friends the Friends tab keeps on the device (HOME-R11).
struct FriendsRepositoryStub: FriendsRepository {
    var list: [Friend] = []
    var pinned: String?
    func friends() async throws -> [Friend] { list }
    func replaceFriends(_ friends: [Friend]) async throws {}
    func declinedRequests() async throws -> Set<String> { [] }
    func decline(_ userID: String) async throws {}
    func dismissedSuggestions() async throws -> Set<String> { [] }
    func dismissSuggestion(_ userID: String) async throws {}
    func lastTable() async throws -> [String]? { nil }
    func saveLastTable(_ friendIDs: [String]) async throws {}
    func pinnedFriend() async throws -> String? { pinned }
    func pinFriend(_ friendID: String?) async throws {}
    func invitedContacts() async throws -> [InvitedContact] { [] }
    func saveInvite(_ invite: InvitedContact) async throws {}
    func removeInvites(_ contactIDs: Set<String>) async throws {}
    func savedTables() async throws -> [SavedTable] { [] }
    func saveTable(_ table: SavedTable) async throws {}
    func deleteTable(_ id: String) async throws {}
}
