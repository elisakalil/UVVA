import DesignSystem
import SwiftUI

/// "Every wine you rate moves your map", on a Cellar with wines until the user closes it.
struct CellarBanner: View {
    var resources: CellarResourcesUIModel
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(resources.bannerTitleText.uppercased())
                .font(UVVAFont.redGrapes(15))
                .tracking(0.6)
            Text(resources.bannerBodyText)
                .font(UVVAFont.sans(12))
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        // Room for the `×`, so the title never runs under it.
        .padding(.trailing, 22)
        .padding(.vertical, 16)
        .padding(.horizontal, 18)
        .overlay(alignment: .topTrailing) { closeButton }
        .foregroundStyle(UVVAColor.mossDeep)
        .background(UVVAColor.creamFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 24)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: resources.closeIcon)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(resources.bannerCloseText)
    }
}
