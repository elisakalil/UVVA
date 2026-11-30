#if os(iOS)
import DesignSystem
import SwiftUI

/// The modes of the scan just above the shutter, as the camera's own (WINELIST-R01): "LABEL · WINE LIST" in a row
/// whose chosen word sits centred over the shutter, in cream with a grape dot under it, the other one faded beside
/// it. A tap on the other word, or a sideways swipe over the camera, slides the row to it.
struct ScanModeBar: View {
    struct Option: Identifiable, Equatable {
        var id: String
        var text: String
    }

    var options: [Option]
    var selection: String
    var accessibilityTitle: String
    var onSelect: (String) -> Void

    private static let spacing: CGFloat = 8
    /// Each word's width, to line the chosen one up under the shutter.
    @State private var widths: [String: CGFloat] = [:]

    var body: some View {
        HStack(spacing: Self.spacing) {
            ForEach(options) { option in
                let isSelected = option.id == selection
                Button {
                    onSelect(option.id)
                } label: {
                    VStack(spacing: 5) {
                        Text(option.text.uppercased())
                            .font(UVVAFont.sans(12, .regular))
                            .tracking(1.6)
                            .lineLimit(1)
                            .fixedSize()
                        Circle()
                            .fill(UVVAColor.grape)
                            .frame(width: 4, height: 4)
                            .opacity(isSelected ? 1 : 0)
                    }
                    .foregroundStyle(UVVAColor.creamFill.opacity(isSelected ? 1 : 0.5))
                    .padding(.horizontal, 12)
                    .frame(height: ScanLayout.modesHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widths[option.id] = $0 }
            }
        }
        .offset(x: offset)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityValue(options.first { $0.id == selection }?.text ?? "")
        .accessibilityAdjustableAction { direction in
            guard let index = options.firstIndex(where: { $0.id == selection }) else { return }
            let next = direction == .increment ? index + 1 : index - 1
            guard options.indices.contains(next) else { return }
            onSelect(options[next].id)
        }
    }
}

private extension ScanModeBar {
    /// How far the centred row moves for the chosen word's centre to be the row's.
    var offset: CGFloat {
        guard let index = options.firstIndex(where: { $0.id == selection }) else { return 0 }
        let sizes = options.map { widths[$0.id] ?? 0 }
        let total = sizes.reduce(0, +) + Self.spacing * CGFloat(max(0, sizes.count - 1))
        let center = sizes.prefix(index).reduce(0, +) + Self.spacing * CGFloat(index) + sizes[index] / 2
        return total / 2 - center
    }
}

/// The foot both cameras of the scan share, so the shutter and the modes over it stay put when the mode changes.
enum ScanLayout {
    static let footHeight: CGFloat = 96
    static let footBottom: CGFloat = 24
    static let modesHeight: CGFloat = 44
}

extension EnvironmentValues {
    /// In the Home's scan the cameras keep room above the shutter for the modes, which the scan draws over them.
    @Entry var reservesScanModes = false
}
#endif
