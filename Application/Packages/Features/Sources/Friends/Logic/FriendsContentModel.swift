import Core
import Foundation

/// What the Friends tab shows, owned by `FriendsViewModel`.
struct FriendsContentModel: Equatable, Sendable {
    var user: FriendsUser?
    var snapshot = FriendsSnapshot()
    var suggestions: [QuickAddSuggestion] = []
    /// FRI-R11c: the wines friends sent the user, newest first.
    var received: [ReceivedWine] = []
    /// FRI-R04b: contacts invited who are not on UVVA yet.
    var invites: [InvitedContact] = []
    var contactsAccess: ContactsAccess = .notDetermined
    /// FRI-R07: the contacts were looked up on UVVA at least once with access given.
    var hasLookedUpContacts = false
    /// The friends were read from the device and the public database was not reached yet.
    var isLoading = true
    /// Something real to show: friends kept on the device, or the public database was asked. Until then the list
    /// stays hidden, so the invite never flashes before the friends.
    var isReady = false
    /// The name of the friend just accepted, for "[name] is now your friend." (FRI-R08a).
    var newFriendName: String?
    /// FRI-R07c: a search by handle, typed with the `@`.
    var handleSearch = HandleSearch.none
}
