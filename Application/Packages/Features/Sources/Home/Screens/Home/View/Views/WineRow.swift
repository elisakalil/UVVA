import Core
import DesignSystem
import SwiftUI

struct WineRow: View {
    var resources = HomeResourcesUIModel()
    var suggestion: PalateWineSuggestion

    var body: some View {
        let wine = suggestion.wine
        let axis = suggestion.axis
        let label = resources.wineRowAxisLabel(axis, level: suggestion.level)

        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(wine.displayName).font(UVVAFont.sans(14.5, .medium))
                Caption(text: label, color: .white)
                    .padding(.top, 10)
            }
            Spacer(minLength: 0)
            // HOME-R22: the match with the user's map, as on the wine's sheet.
            // The thinnest stroke, with a smaller "%", as the friend's match on its card: light beside the name.
            Text("\(Text(resources.compatibilityNumber(suggestion.match)))\(Text(resources.compatibilitySign).font(UVVAFont.sans(11, .ultraLight)))")
                .font(UVVAFont.sans(19, .ultraLight))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(.white.opacity(0.9))
                .accessibilityLabel(resources.wineRowMatchAccessibility(suggestion.match))
            Image(systemName: resources.wineRowChevronIcon)
                .font(.system(size: 12, weight: .light))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
    }
}
