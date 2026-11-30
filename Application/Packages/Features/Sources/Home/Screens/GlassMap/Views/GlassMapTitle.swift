import DesignSystem
import SwiftUI

/// A title over the map full screen and its place sheet, as the section titles of You.
struct GlassMapTitle: View {
    var text: String

    var body: some View {
        Text(text.uppercased())
            .font(UVVAFont.redGrapes(16))
            .tracking(0.64)
    }
}
