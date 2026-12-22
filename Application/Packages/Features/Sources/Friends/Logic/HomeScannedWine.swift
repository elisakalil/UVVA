import Combine
import Core

/// CELLAR-R16c: a wine read by the Home's scanner for friends, shown on their maps in Friend Wine, over the Home: no
/// stop at the Friends tab or at a profile first. `host` is the profile (one friend) or the table (more) that reads
/// the wine against the maps and sends it; only its Friend Wine shows.
public struct HomeScannedWine: Identifiable {
    public let id: String
    let host: any ScannedWineHost
}

/// What shows a scanned wine's Friend Wine and acts on it: a friend's profile or a table.
@MainActor
protocol ScannedWineHost: AnyObject, ObservableObject {
    var scannedFriendWine: FriendWineUIModel? { get }
    func sendWine() async
    func addWineToCellar()
    func loadWineSendStatus(_ wineID: String) async
    func closeWine()
    func wineDismissed()
}

extension FriendProfileViewModel: ScannedWineHost {
    var scannedFriendWine: FriendWineUIModel? { uiModel.friendWine }
}

extension GroupTableViewModel: ScannedWineHost {
    var scannedFriendWine: FriendWineUIModel? { uiModel.friendWine }
}
