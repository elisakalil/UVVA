import DesignSystem
import SwiftUI

/// The grid and list buttons, then the filters, which scroll sideways (CELLAR-R06, R10).
struct CellarFilterBar: View {
    var resources: CellarResourcesUIModel
    var viewMode: CellarViewMode
    var chips: [CellarChipUIModel]
    var isEnabled: Bool
    var isFiltered: Bool
    var onViewMode: (CellarViewMode) -> Void
    var onChip: (CellarFacet) -> Void
    var onClear: () -> Void

    /// The view buttons: 30-point circles, 6 apart, past the gutter.
    private static let gutter: CGFloat = 24
    private static let buttonSize: CGFloat = 30
    private static let buttonSpacing: CGFloat = 6
    /// Where the chips start at rest: past the gutter, the two 30-point buttons and the gaps.
    private static let chipsInset: CGFloat = gutter + buttonSize + buttonSpacing + buttonSize + 8

    var body: some View {
        // The chips scroll the full width, under the two view buttons: no band of background beside them.
        ZStack(alignment: .leading) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(chips) { chip in
                        Button { onChip(chip.facet) } label: { chipLabel(chip) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(chip.isActive ? .isSelected : [])
                    }
                    if isFiltered {
                        Button(action: onClear) {
                            Text(resources.clearText.uppercased())
                                .font(UVVAFont.sans(10))
                                .tracking(1.8)
                                .opacity(0.7)
                                .padding(.horizontal, 6)
                                .frame(minHeight: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, Self.chipsInset)
                .padding(.trailing, 24)
            }
            .scrollIndicators(.hidden)
            // The chips passing under the two buttons are cut out where the buttons are, so an empty circle shows
            // the page itself. The cut is fixed to the bar: scrolling moves nothing in it and redraws nothing.
            .mask {
                Rectangle()
                    .overlay(alignment: .leading) {
                        buttonCircles.blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.45)
            HStack(spacing: Self.buttonSpacing) {
                modeButton(.grid, icon: resources.gridIcon, label: resources.gridViewText)
                modeButton(.list, icon: resources.listIcon, label: resources.listViewText)
            }
            .padding(.leading, Self.gutter)
        }
        .foregroundStyle(UVVAColor.creamFill)
    }

    /// Where the two view buttons sit, as filled circles: the shape cut out of the chips.
    private var buttonCircles: some View {
        HStack(spacing: Self.buttonSpacing) {
            Circle().frame(width: Self.buttonSize, height: Self.buttonSize)
            Circle().frame(width: Self.buttonSize, height: Self.buttonSize)
        }
        .padding(.leading, Self.gutter)
    }

    private func modeButton(_ mode: CellarViewMode, icon: String, label: String) -> some View {
        let isOn = viewMode == mode
        return Button { onViewMode(mode) } label: {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .light))
                .foregroundStyle(isOn ? UVVAColor.mossDeep : UVVAColor.creamFill)
                .frame(width: Self.buttonSize, height: Self.buttonSize)
                .background {
                    if isOn {
                        Circle().fill(UVVAColor.creamFill)
                    } else {
                        // Empty: the chips are cut out under it, so the page shows through.
                        Circle().strokeBorder(UVVAColor.creamFill.opacity(0.4), lineWidth: 0.5)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func chipLabel(_ chip: CellarChipUIModel) -> some View {
        HStack(spacing: 7) {
            Text(chip.label)
                .font(UVVAFont.sans(11.5))
                .lineLimit(1)
            Image(systemName: resources.chipIcon)
                .font(.system(size: 7, weight: .regular))
                .opacity(0.8)
        }
        .foregroundStyle(chip.isActive ? UVVAColor.mossDeep : UVVAColor.creamFill)
        .padding(.horizontal, 13)
        .frame(height: 30)
        .background {
            if chip.isActive {
                Capsule().fill(UVVAColor.creamFill)
            } else {
                Capsule().strokeBorder(UVVAColor.creamFill.opacity(0.4), lineWidth: 0.5)
            }
        }
        .contentShape(Capsule())
    }
}
