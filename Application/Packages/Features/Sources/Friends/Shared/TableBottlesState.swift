import DesignSystem
import SwiftUI

/// The bottles once they are there; until then, the room the menu will take, under the grape curtain the card draws
/// (HOME-R10c), or a line that says none fits.
struct TableBottlesState<Content: View>: View {
    var resources: TableResourcesUIModel
    var bottles: [TableBottleUIModel]?
    @ViewBuilder var content: ([TableBottleUIModel]) -> Content

    /// About three courses, so the card opens near the size it will have.
    static var loadingHeight: CGFloat { 220 }

    var body: some View {
        if let bottles {
            if bottles.isEmpty {
                Text(resources.noBottlesText).font(UVVAFont.sans(12.5)).opacity(0.75).padding(.vertical, 16)
            } else {
                content(bottles)
            }
        } else {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Self.loadingHeight)
                .accessibilityElement()
                .accessibilityLabel(resources.buildingText)
        }
    }
}
