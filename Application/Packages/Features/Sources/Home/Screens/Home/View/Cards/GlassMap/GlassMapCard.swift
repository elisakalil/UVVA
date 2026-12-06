import DesignSystem
import SwiftUI

/// "Where your glass has been" at the top of the Home (HOME-R06): the title, the regions and countries, and the
/// world, still.
/// A tap opens the map full screen (HOME-R06a); with nothing on it yet, the card invites the first scan instead.
/// The card stays under its grape curtain until the map is drawn in full, so it never shows half drawn.
struct GlassMapCard: View {
    var resources = HomeResourcesUIModel()
    var model: GlassMapCardModel
    var onOpen: () -> Void = {}
    var onScan: () -> Void = {}

    /// The whole Home is being read again.
    @Environment(\.cardIsLoading) private var isReloading
    /// The map's still image is drawn for what the card shows now.
    @State private var isMapReady: Bool

    init(resources: HomeResourcesUIModel = HomeResourcesUIModel(), model: GlassMapCardModel,
         onOpen: @escaping () -> Void = {}, onScan: @escaping () -> Void = {}) {
        self.resources = resources
        self.model = model
        self.onOpen = onOpen
        self.onScan = onScan
        // A card made again (a Home made anew) whose map is already painted starts without its curtain: raised for
        // its first frame, the curtain was seen fading out as if the card were loading.
        _isMapReady = State(initialValue: GlassWorldMap.hasStillImage(of: model.map, palette: .homeCard))
    }

    private var isLoading: Bool { isReloading || !isMapReady }

    var body: some View {
        FrostedCard(radius: UVVARadius.hero, padding: 26, cachesRim: true) {
            VStack(alignment: .leading, spacing: 0) {
                // Plain and medium (UVVAFont draws `.regular` one step heavier): the title stands out by its weight,
                // not its size.
                Text(resources.glassMapCardTitle)
                    .font(UVVAFont.sans(22, .regular))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Text(model.isEmpty ? resources.glassMapCardEmptyText : resources.glassMapCardSummary(model))
                    .font(UVVAFont.sans(14))
                    .lineSpacing(4)
                    .opacity(0.84)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)

                // Drawn once and still: the map only moves full screen, so the Home scrolls as light as before.
                GlassWorldMap(model: model.map, onExpand: model.isEmpty ? onScan : onOpen, showsLegend: false,
                              palette: .homeCard, onStillReady: { isMapReady = $0 })
                    .padding(.top, 28)

                if model.isEmpty {
                    PillButton(tint: .white, action: onScan) { Text(resources.homeHeaderScanLabel) }
                        .padding(.top, 28)
                }
            }
        }
        .environment(\.cardIsLoading, isLoading)
        .contentShape(Rectangle())
        .onTapGesture(perform: tap)
        .allowsHitTesting(!isLoading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, tap)
    }

    private func tap() { model.isEmpty ? onScan() : onOpen() }
}
