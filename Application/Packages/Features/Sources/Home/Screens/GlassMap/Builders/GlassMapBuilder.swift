import Core
import DesignSystem
import Foundation

/// Pins the tasted wines at their region, or at the middle of their country when the region is not on record. Wines
/// from one place share a pin (HOME-R06). Only the tasted wines count: the courses finished are not on the map.
struct GlassMapBuilder: Sendable {
    var atlas = WorldAtlas.shared

    func build(tasted: [CellarEntry]) -> GlassMapUIModel {
        var pins: [String: GlassMapPin] = [:]
        for entry in tasted {
            guard let at = atlas.coordinate(region: entry.region, country: entry.country) else { continue }
            let id = "\(at.lon),\(at.lat)"
            let wine = GlassMapWine(id: entry.id, name: entry.name,
                                       detail: [entry.producer, entry.vintage.map(String.init)]
                                           .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
            if pins[id] != nil {
                pins[id]?.count += 1
                pins[id]?.wines.append(wine)
            } else {
                // A wine pinned at the middle of its country is named by the country, not by a region found nowhere.
                let name = at.region ?? entry.country.flatMap { $0.isEmpty ? nil : $0 } ?? entry.name
                pins[id] = GlassMapPin(id: id, lon: at.lon, lat: at.lat, name: name, wines: [wine])
            }
        }
        return GlassMapUIModel(pins: pins.values
            .map { pin in
                var pin = pin
                pin.wines.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                return pin
            }
            .sorted { $0.id < $1.id })
    }
}
