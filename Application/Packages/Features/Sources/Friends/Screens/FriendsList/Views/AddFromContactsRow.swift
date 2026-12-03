import DesignSystem
import SwiftUI

/// FRI-R04a: the first line of the search, before any friend. Opens the contacts list, like "Invite friends"
/// (FRI-R06). The icon sits where the avatars sit, so the line reads as one of the rows.
struct AddFromContactsRow: View {
    var text: String
    var icon: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .ultraLight))
                    .frame(width: 38, height: 38)
                    .accessibilityHidden(true)
                Text(text)
                    .font(UVVAFont.sans(15))
                    .opacity(0.94)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 15)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Rectangle().fill(UVVAColor.creamFill.opacity(0.16)).frame(height: 0.5)
        }
    }
}
