import Foundation

/// Whether what has been read of a label already says what the reading needs from it (CELLAR-R17): the alcohol, and
/// what the wine is made of or where it comes from (a grape, an appellation or a region). The back label's scan
/// then stops as soon as the camera reads nothing new, instead of waiting out a longer pause.
public enum LabelCoverage {
    public static func isCovered(_ facts: LabelFacts) -> Bool {
        facts.alcohol != nil && (!facts.grapes.isEmpty || facts.appellation != nil || facts.region != nil)
    }
}
