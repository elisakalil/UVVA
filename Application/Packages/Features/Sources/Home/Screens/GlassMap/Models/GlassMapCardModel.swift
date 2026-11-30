import Foundation

/// The first card of the Home (HOME-R06): the map, and how many regions and countries the tasted wines came from.
struct GlassMapCardModel: Equatable, Sendable {
    var map: GlassMapUIModel
    /// The wines with a verdict, placed on the map or not.
    var wines: Int
    /// The regions they came from.
    var regions: Int
    /// The countries they came from.
    var countries: Int

    /// Nothing tasted and no region learned: the card invites the first scan instead.
    var isEmpty: Bool { wines == 0 && map.pins.isEmpty }
}
