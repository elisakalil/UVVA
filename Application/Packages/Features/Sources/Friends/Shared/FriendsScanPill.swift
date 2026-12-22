import DesignSystem
import SwiftUI

/// FRI-R12a: the scan of a friend and of the table, drawn as the Home's (HOME-R03): the white pill with the scan
/// icon, so the same action looks the same everywhere. The title says who the wine is read for.
struct FriendsScanPill: View {
    var title: String
    var action: () -> Void

    var body: some View {
        PillButton(tint: .white, action: action) {
            HStack(spacing: 9) {
                ScanIcon()
                    .stroke(style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
                    .frame(width: 17, height: 17)
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 18)
        }
    }
}
