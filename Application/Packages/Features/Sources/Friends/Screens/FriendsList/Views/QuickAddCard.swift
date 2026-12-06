import DesignSystem
import SwiftUI

/// A contact on UVVA (FRI-R07), as a card in the Quick add strip: the avatar with `+`, and the name.
/// Tapping it sends the request (FRI-R08): the card leaves the strip and the contact waits, faded, at the end of the
/// list (FRI-R04b). "Not now" (FRI-R09) stays in the long press and among the accessibility actions.
struct QuickAddCard: View {
    var resources: FriendsResourcesUIModel
    var row: QuickAddRowUIModel
    var onAdd: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        Button(action: onAdd) {
            VStack(spacing: 8) {
                FriendsAvatar(photo: row.photo, size: 46)
                    .overlay(alignment: .topTrailing) { badge.offset(x: 4, y: -2) }
                Text(row.name)
                    .font(UVVAFont.sans(11.5))
                    .opacity(0.88)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: 74)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(resources.dismissText, systemImage: resources.dismissIcon, action: onDismiss)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.name)
        .accessibilityValue(row.signature)
        .accessibilityHint(resources.addText)
        .accessibilityAction(named: resources.dismissText, onDismiss)
    }

    private var badge: some View {
        Text(verbatim: "+")
            .font(UVVAFont.sans(12, .ultraLight))
            .opacity(0.85)
            .frame(width: 15, height: 15)
            .background(UVVAColor.moss, in: Circle())
            .overlay(Circle().strokeBorder(UVVAColor.creamFill.opacity(0.45), lineWidth: 0.5))
    }
}
