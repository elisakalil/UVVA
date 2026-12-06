import DesignSystem
import SwiftUI

/// FRI-R07c: the person found by their handle in the search: who they are, and "Add" (FRI-R08). Once asked, "Added",
/// which takes the request back (D11); when they already asked the user, "Accept".
struct HandleResultRow: View {
    var resources: FriendsResourcesUIModel
    var row: HandleResultRowUIModel
    var onAdd: () -> Void
    var onCancel: () -> Void
    var onAccept: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            FriendsPersonLabel(name: row.name, signature: row.signature, photo: row.photo, handle: row.handleText)
            if row.hasAsked {
                FriendsPillButton(title: resources.acceptText, isSolid: true, action: onAccept)
            } else {
                FriendsPillButton(title: row.isRequested ? resources.addedText : resources.addText,
                                  isSolid: row.isRequested, action: row.isRequested ? onCancel : onAdd)
            }
        }
        .padding(.vertical, 15)
    }
}
