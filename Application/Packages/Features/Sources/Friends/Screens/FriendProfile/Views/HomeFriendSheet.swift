import Core
import CoreUI
import DesignSystem
import SwiftUI

public extension View {
    /// HOME-R11: the friend opened from the Home's match card, in a sheet over the Home that rises to 95 % of the
    /// screen. While the friends are read, the sheet shows the grape curtain.
    func homeFriendSheet(_ friends: FriendsViewModel?, newNote: Binding<NewNoteViewModel?>) -> some View {
        modifier(HomeFriendSheetModifier(friends: friends, newNote: newNote))
    }
}

private struct HomeFriendSheetModifier: ViewModifier {
    var friends: FriendsViewModel?
    var newNote: Binding<NewNoteViewModel?>

    func body(content: Content) -> some View {
        if let friends {
            content.modifier(Presenter(friends: friends, newNote: newNote))
        } else {
            content
        }
    }

    private struct Presenter: ViewModifier {
        @ObservedObject var friends: FriendsViewModel
        var newNote: Binding<NewNoteViewModel?>

        func body(content: Content) -> some View {
            content.sheet(item: Binding(get: { friends.homeFriend }, set: { if $0 == nil { friends.closeFriend() } })) { _ in
                HomeFriendSheet(friends: friends, newNote: newNote)
            }
        }
    }
}

/// The friend, or the loading while they are read.
private struct HomeFriendSheet: View {
    @ObservedObject var friends: FriendsViewModel
    var newNote: Binding<NewNoteViewModel?>

    var body: some View {
        ZStack {
            if let profile = friends.homeFriend?.profile {
                FriendProfileView(viewModel: profile, newNote: newNote)
                    .transition(.opacity)
            } else {
                loading.transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: friends.homeFriend?.profile != nil)
        .presentationDetents([.fraction(0.95)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
    }

    private var loading: some View {
        ZStack {
            PageBackground(photo: UVVAPhoto.hills, veiled: true)
            GrapeCurtain()
        }
    }
}
