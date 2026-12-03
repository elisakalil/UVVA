import Foundation

/// "Where your glass has been" (HOME-R06): the places of the tasted wines.
struct GlassMapUIModel: Equatable, Sendable {
    var pins: [GlassMapPin] = []
}

/// A place of tasted wines, painted on the land.
struct GlassMapPin: Equatable, Identifiable, Sendable {
    var id: String
    var lon: Double
    var lat: Double
    /// The region the wines came from, or their country when the region is not on record.
    var name: String
    /// How many tasted wines share the place.
    var count: Int = 1
    /// The tasted wines of the place, by name.
    var wines: [GlassMapWine] = []
}

/// A tasted wine in the sheet of its place.
struct GlassMapWine: Equatable, Identifiable, Sendable {
    /// The Cellar entry, which its note opens on.
    var id: String
    var name: String
    /// "Château La Mothe du Barry · 2010".
    var detail: String
}
