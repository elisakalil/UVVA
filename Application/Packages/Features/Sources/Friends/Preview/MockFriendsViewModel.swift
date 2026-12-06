#if DEBUG
import Combine
import Foundation

/// The Friends tab with fixed rows, for previews.
final class MockFriendsViewModel: FriendsViewModelProtocol {
    @Published private(set) var uiModel = FriendsUIModel()
    @Published private(set) var profile: MockFriendProfileViewModel?
    @Published private(set) var groupTable: MockGroupTableViewModel?

    init(empty: Bool = false) {
        var model = FriendsUIModel()
        model.isLoading = false
        model.isReady = true
        model.quickAdd = .suggestions([
            QuickAddRowUIModel(id: "sofia", name: "Sofia Reis", signature: "FLORAL · FRUIT · ACIDITY"),
            QuickAddRowUIModel(id: "joao", name: "João Lima", signature: "TANNIN · OAK · BODY")
        ])
        if empty {
            model.isEmpty = true
        } else {
            model.countText = "3 friends"
            model.canSelect = true
            model.requests = [FriendRequestRowUIModel(id: "ana", name: "Ana", signature: "SPICE · FRUIT · BODY")]
            model.friends = [
                FriendRowUIModel(id: "bia", name: "Bia Damas", handleText: "@biadamas", compatibilityText: "74%"),
                FriendRowUIModel(id: "marina", name: "Marina Alves", handleText: "@marina", compatibilityText: "82%"),
                FriendRowUIModel(id: "rui", name: "Rui das Neves", handleText: "@ruineves", compatibilityText: "61%")
            ]
            model.pending = [
                PendingFriendRowUIModel(id: "added-joao", name: "João Lima", statusText: "ADDED"),
                PendingFriendRowUIModel(id: "invited-carla", name: "Carla Souza", statusText: "INVITED")
            ]
        }
        uiModel = model
    }

    func openFriend(_ id: String) { profile = MockFriendProfileViewModel() }
    func closeFriend() { profile = nil }
    func updateQuery(_ query: String) {
        var model = uiModel
        model.query = query
        model.isSearching = !query.isEmpty
        uiModel = model
    }
    func startSelecting() {
        var model = uiModel
        model.isSelecting = true
        model.selectButtonText = "Pick at least two friends"
        uiModel = model
    }
    func cancelSelecting() {
        var model = uiModel
        model.isSelecting = false
        model.selectedIDs = []
        uiModel = model
    }
    func toggle(_ id: String) {
        var model = uiModel
        if model.selectedIDs.contains(id) { model.selectedIDs.remove(id) } else { model.selectedIDs.insert(id) }
        model.canFindBottle = model.selectedIDs.count >= 2
        model.selectButtonText = model.canFindBottle ? "Find a bottle for these \(model.selectedIDs.count)" : "Pick at least two friends"
        uiModel = model
    }
    func findBottle() { groupTable = MockGroupTableViewModel() }
    func closeGroupTable() { groupTable = nil }
    func load() async {}
    func reload() async {}
    func accept(_ id: String) async {}
    func decline(_ id: String) async {}
    func add(_ id: String) async {}
    func cancelRequest(_ id: String) async {}
    func dismissSuggestion(_ id: String) async {}
    func askForContacts() async {}
    func addFriends() async {}
    func openInvite() {}
    func closeInvite() {}
    func openReceived(_ id: String) async {}
    func dismissReceived(_ id: String) {
        uiModel.received.removeAll { $0.id == id }
    }
    func closeReceived() {}
    func closeSavedTable() {}
    func addReceivedToCellar() {}
    func receivedDismissed() {}
}
#endif
