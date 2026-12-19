import DesignSystem
import Foundation

/// What a step of the tour says and where it points (HOME-R31).
struct TourStep {
    var title: String
    var body: String
    /// The `spotlightAnchor` id of the area.
    var target: String
    /// Used when the target is not on screen.
    var fallback: String?
    var cornerRadius: CGFloat
    /// How far the light reaches past the area.
    var padding: CGFloat

    /// HOME-R31: four steps; "Where your glass has been" comes first, the tabs last.
    static let all: [TourStep] = [
        TourStep(title: String(localized: "Where your glass has been", bundle: .module),
                 body: String(localized: "Every wine you rate shows up here, where it was made.", bundle: .module),
                 target: HomeSpotlightID.glassMap, cornerRadius: 38, padding: 6),
        TourStep(title: String(localized: "Scan a label or wine list", bundle: .module),
                 body: String(localized: "Tap Scan and photograph a label or a wine list.", bundle: .module),
                 target: HomeSpotlightID.scan, cornerRadius: 28, padding: 6),
        TourStep(title: String(localized: "Learn about wine", bundle: .module),
                 body: String(localized: "Short lessons on regions, grapes and tasting.", bundle: .module),
                 target: AppTab.learn.spotlightID, cornerRadius: 24, padding: 8),
        TourStep(title: String(localized: "Set a table", bundle: .module),
                 body: String(localized: "Compare palates with friends. UVVA picks the wines for dinner.", bundle: .module),
                 target: AppTab.friends.spotlightID, cornerRadius: 24, padding: 8)
    ]
}
