import Core
import Foundation

/// FRI-R10a: one friend at most is pinned to the Home's match card (HOME-R11); pinning one unpins the one before.
@MainActor
struct PinnedFriendUseCase: PinnedFriendUseCaseProtocol {
    let friends: any FriendsRepository

    func load() async -> String? { try? await friends.pinnedFriend() }

    func pin(_ friendID: String?) async throws -> String? {
        let before = try? await friends.pinnedFriend()
        try await friends.pinFriend(friendID)
        // A friend removed since was unpinned with them (D4): nobody to name.
        guard let friendID, let before, before != friendID else { return nil }
        return (try? await friends.friends())?.first { $0.id == before }?.name
    }
}
