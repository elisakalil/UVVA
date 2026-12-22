import Core
import CoreUI
import SwiftUI

public extension View {
    /// CELLAR-R16c: the wine the Home's scanner read for friends, in Friend Wine over the Home, where the scanner was.
    func homeScannedWineSheet(_ friends: FriendsViewModel?) -> some View {
        modifier(HomeScannedWineModifier(friends: friends))
    }
}

private struct HomeScannedWineModifier: ViewModifier {
    var friends: FriendsViewModel?

    func body(content: Content) -> some View {
        if let friends {
            content.modifier(Presenter(friends: friends))
        } else {
            content
        }
    }

    private struct Presenter: ViewModifier {
        @ObservedObject var friends: FriendsViewModel

        func body(content: Content) -> some View {
            content.sheet(item: Binding(get: { friends.homeScannedWine },
                                        set: { if $0 == nil { friends.closeScannedWine() } }),
                          onDismiss: friends.scannedWineDismissed) { scanned in
                wineContent(scanned.host)
            }
        }

        /// The host as its own type, for the view to observe it.
        private func wineContent(_ host: some ScannedWineHost) -> AnyView {
            AnyView(ScannedWineContent(host: host, onGone: friends.closeScannedWine))
        }
    }
}

/// The host's Friend Wine; once the host closes it (added to the Cellar), the sheet goes too.
private struct ScannedWineContent<Host: ScannedWineHost>: View {
    @ObservedObject var host: Host
    var onGone: () -> Void

    var body: some View {
        Group {
            if let wine = host.scannedFriendWine {
                FriendWineView(model: wine, onPrimary: { Task { await host.sendWine() } },
                               onAddToCellar: host.addWineToCellar)
                    .task(id: wine.id) { await host.loadWineSendStatus(wine.id) }
            }
        }
        .onChange(of: host.scannedFriendWine == nil) { _, gone in if gone { onGone() } }
    }
}
