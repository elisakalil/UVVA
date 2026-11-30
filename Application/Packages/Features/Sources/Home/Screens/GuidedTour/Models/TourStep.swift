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

    /// HOME-R31: five steps; "Where your glass has been" comes first, the tabs last.
    static let all: [TourStep] = [
        TourStep(title: String(localized: "Where your glass has been", bundle: .module),
                 body: String(localized: "Every wine you rate shows up on this map, at the place it was made. The more bottles from one place, the deeper its color. The regions of the courses you finish show up too.", bundle: .module),
                 target: HomeSpotlightID.glassMap, cornerRadius: 38, padding: 6),
        TourStep(title: String(localized: "Scan a label", bundle: .module),
                 body: String(localized: "Tap + and photograph the front and back of a bottle. UVVA reads the label and keeps the wine in your cellar. Every wine you rate moves your map.", bundle: .module),
                 target: HomeSpotlightID.scan, cornerRadius: 23, padding: 6),
        TourStep(title: String(localized: "Learn about wine", bundle: .module),
                 body: String(localized: "Short lessons on regions, grapes and tasting, a few minutes at a time. Finish a course and share your certificate.", bundle: .module),
                 target: AppTab.learn.spotlightID, cornerRadius: 24, padding: 8),
        TourStep(title: String(localized: "Your cellar", bundle: .module),
                 body: String(localized: "The wines you have tasted, with your rating, and the ones you want to try, each with its match to your map.", bundle: .module),
                 target: AppTab.cellar.spotlightID, cornerRadius: 24, padding: 8),
        TourStep(title: String(localized: "Set a table", bundle: .module),
                 body: String(localized: "Add friends and see how your palates compare. Set a table and UVVA picks three bottles and a dinner menu for everyone.", bundle: .module),
                 target: AppTab.friends.spotlightID, cornerRadius: 24, padding: 8)
    ]
}
