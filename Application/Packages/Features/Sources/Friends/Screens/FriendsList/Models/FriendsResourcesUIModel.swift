import Foundation

struct FriendsResourcesUIModel {
    var titleText = String(localized: "Your Friends", bundle: .module)
    var requestsText = String(localized: "Requests", bundle: .module)
    var quickAddText = String(localized: "Quick add", bundle: .module)
    var acceptText = String(localized: "Accept", bundle: .module)
    var declineText = String(localized: "Decline", bundle: .module)
    var addText = String(localized: "Add", bundle: .module)
    var dismissText = String(localized: "Not now", bundle: .module)
    var compareTitleText = String(localized: "Find out what your friends like to drink", bundle: .module)
    var addFriendsText = String(localized: "Invite friends", bundle: .module)
    var needTwoFriendsText = String(localized: "Add at least two friends to find a wine for everyone.", bundle: .module)
    var inviteTitleText = String(localized: "Share your palate", bundle: .module)
    var inviteHeadingText = String(localized: "This is my wine palate", bundle: .module)
    var allowContactsText = String(localized: "Allow contacts", bundle: .module)
    var deniedAccessText = String(localized: "UVVA can't see your contacts. Allow it in Settings to find friends who are already here.", bundle: .module)
    var openSettingsText = String(localized: "Open Settings", bundle: .module)
    var removeReceivedText = String(localized: "Remove received wine", bundle: .module)
    var dismissIcon = "xmark"
    var searchIcon = "magnifyingglass"
    var pickPromptText = String(localized: "Who’s drinking? Pick your friends and we’ll find the wine everyone will love.", bundle: .module)
    var buildTableText = String(localized: "Find a wine for everyone", bundle: .module)
    var cancelText = String(localized: "Cancel", bundle: .module)
    var pickAtLeastTwoText = String(localized: "Pick at least two friends", bundle: .module)
    var searchPromptText = String(localized: "Search by name or @handle", bundle: .module)
    var addFromContactsText = String(localized: "Add from contacts", bundle: .module)
    var addFromContactsIcon = "person.crop.square"
    var noMatchesText = String(localized: "No friend by that name.", bundle: .module)
    var loadingText = String(localized: "Loading friends", bundle: .module)

    /// FRI-R07c: while the handle is looked up.
    func lookingFor(_ handle: String) -> String { String(localized: "Looking for @\(handle)…", bundle: .module) }

    /// FRI-R07c: nobody holds the handle, or they have no map yet.
    func noOneGoesBy(_ handle: String) -> String {
        String(localized: "No one goes by @\(handle) on UVVA.", bundle: .module)
    }

    /// Over the closest names, when none holds the search as typed.
    func closest(_ query: String) -> String {
        String(localized: "Closest to “\(query)”", bundle: .module)
    }

    var sentToYouText = String(localized: "Sent to you", bundle: .module)
    /// FRI-R04b: a request the user sent, not answered yet; a contact invited, not on UVVA yet.
    var addedText = String(localized: "Added", bundle: .module)
    var invitedText = String(localized: "Invited", bundle: .module)

    /// FRI-R11c: "Marina sent you a wine", read by VoiceOver on the ticket.
    func sentYouAWine(_ name: String) -> String { String(localized: "\(name) sent you a wine", bundle: .module) }

    /// FRI-R11c: "from Marina", under the name of a wine received.
    func sentFrom(_ name: String) -> String { String(localized: "from \(name)", bundle: .module) }

    /// FRI-R11c: under the percentage of a ticket, "87% match".
    var matchText = String(localized: "match", bundle: .module)

    /// FRI-R11c: what tapping a ticket does, read by VoiceOver.
    var seeOnYourMapText = String(localized: "See it on your map", bundle: .module)

    func findBottle(_ count: Int) -> String {
        String(localized: "Find the wine for these \(count)", bundle: .module)
    }

    func tableFull(_ count: Int) -> String {
        String(localized: "A table seats you and \(count) friends", bundle: .module)
    }

    func count(_ friends: Int) -> String {
        friends == 1 ? String(localized: "1 friend", bundle: .module)
                     : String(localized: "\(friends) friends", bundle: .module)
    }

    func compatibility(_ value: Int) -> String { "\(value)%" }

    func newFriend(_ name: String) -> String {
        String(localized: "\(name) is now your friend.", bundle: .module)
    }

    func inviteMessage(_ link: URL) -> String {
        String(localized: "This is my wine palate. Map yours on UVVA and we'll find the perfect wine to drink together. \(link.absoluteString)", bundle: .module)
    }
}
