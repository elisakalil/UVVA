import Combine

@MainActor
public protocol FriendsViewModelProtocol: ObservableObject {
    associatedtype ProfileModel: FriendProfileViewModelProtocol
    associatedtype GroupTableModel: GroupTableViewModelProtocol
    var uiModel: FriendsUIModel { get }
    /// The friend open over the list (FRI-R10).
    var profile: ProfileModel? { get }
    /// HOME-R11: a friend is open in a sheet over the Home.
    var isFriendOverHome: Bool { get }
    func openFriend(_ id: String)
    func closeFriend()
    /// "Search by name".
    func updateQuery(_ query: String)
    /// The group table open over the list (FRI-R19).
    var groupTable: GroupTableModel? { get }
    func startSelecting()
    func cancelSelecting()
    func toggle(_ id: String)
    func findBottle()
    func closeGroupTable()
    /// Every time the tab opens; the public database is read at most every `refreshInterval`.
    func load() async
    /// Pull to refresh: reads the public database now.
    func reload() async
    func accept(_ id: String) async
    func decline(_ id: String) async
    func add(_ id: String) async
    /// Tapping "Requested" (D11).
    func cancelRequest(_ id: String) async
    func dismissSuggestion(_ id: String) async
    func askForContacts() async
    /// FRI-R06: the contacts list, to add and invite friends.
    func addFriends() async
    func openInvite()
    func closeInvite()
    /// FRI-R11c: a wine a friend sent opens in a large sheet, from "Sent to you" or its push.
    func openReceived(_ id: String) async
    func dismissReceived(_ id: String)
    func closeReceived()
    /// FRI-R15b: a kept table opened from You › Settings › Tables closes.
    func closeSavedTable()
    /// "Add to cellar" on a wine received: closes it, then the Cellar's new note opens.
    func addReceivedToCellar()
    func receivedDismissed()
}

public extension FriendsViewModelProtocol {
    var isFriendOverHome: Bool { false }
}
