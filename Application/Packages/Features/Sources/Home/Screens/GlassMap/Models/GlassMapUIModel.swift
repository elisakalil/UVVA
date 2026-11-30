import Foundation

/// "Where your glass has been" (HOME-R06): the regions of finished courses and the places of tasted wines.
struct GlassMapUIModel: Equatable, Sendable {
    var pins: [GlassMapPin] = []

    func pins(_ kind: GlassMapPin.Kind) -> [GlassMapPin] { pins.filter { $0.kind == kind } }
}

struct GlassMapPin: Equatable, Identifiable, Sendable {
    enum Kind: Equatable, Sendable { case region, bottle }

    var id: String
    var kind: Kind
    var lon: Double
    var lat: Double
    /// The region course, or the place of the wines pinned there.
    var name: String
    /// How many tasted wines share the place; 1 for a region.
    var count: Int = 1
    /// The tasted wines of the place, by name; none for a region.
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
