import Core
import DesignSystem
import Foundation

/// Pins the regions of finished courses at their true places, and the tasted wines at their region, or at the middle
/// of their country when the region is not on record. Wines from one place share a pin (HOME-R06).
struct GlassMapBuilder: Sendable {
    var atlas = WorldAtlas.shared
    var regionCoordinates = RegionAtlas.shared.regions

    /// `certificates`: every course finished, only the regions are pinned; `courses`: the catalog, by id, for the
    /// title and country of a region not in the region atlas.
    func build(certificates: [Certificate], courses: [String: Course], tasted: [CellarEntry]) -> GlassMapUIModel {
        GlassMapUIModel(pins: regionPins(certificates.filter { $0.kind == .region }, courses: courses) + bottlePins(tasted))
    }

    private func regionPins(_ certificates: [Certificate], courses: [String: Course]) -> [GlassMapPin] {
        var seen = Set<String>()
        return certificates.compactMap { certificate in
            guard seen.insert(certificate.courseID).inserted else { return nil }
            let course = courses[certificate.courseID]
            let at: (lon: Double, lat: Double)? = {
                if let known = regionCoordinates[certificate.courseID], known.count == 2 { return (known[0], known[1]) }
                return atlas.coordinate(region: course?.title, country: course?.countries.first).map { ($0.lon, $0.lat) }
            }()
            guard let at else { return nil }
            return GlassMapPin(id: certificate.courseID, kind: .region, lon: at.lon, lat: at.lat,
                               name: course?.title ?? certificate.courseID)
        }
        .sorted { $0.id < $1.id }
    }

    private func bottlePins(_ tasted: [CellarEntry]) -> [GlassMapPin] {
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
                pins[id] = GlassMapPin(id: id, kind: .bottle, lon: at.lon, lat: at.lat, name: name, wines: [wine])
            }
        }
        return pins.values
            .map { pin in
                var pin = pin
                pin.wines.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                return pin
            }
            .sorted { $0.id < $1.id }
    }
}
