import CoreGraphics
import Foundation

/// Rough outlines of the continents, flat `[lon, lat, ...]`, drawn through the sea (Gibraltar, the Mediterranean,
/// Suez and the Red Sea, the Bosporus, the Caucasus, the Urals, Panama, Timor). The atlas has Africa, Europe and Asia
/// as one piece of land, and the Americas as another: these cut them apart, so the paint of a place stays on its own
/// continent (HOME-R06). Asia is what none of them holds.
enum WorldContinents {
    static let europe: [Double] = [
        -30, 35.9, -5.6, 35.9, -1, 37.0, 9, 37.6, 11.5, 37.5, 12.0, 36.0, 14, 35.3, 20, 34.5, 26, 34.5, 27.5, 35.5,
        26.5, 37.5, 26.2, 40.0, 29.0, 41.0, 29.2, 41.3, 30, 42.5, 41.5, 42.5, 41.5, 43.5, 47.5, 43.5, 47, 45,
        51.5, 47, 60, 52, 60, 68, 66, 70, 66, 82, -30, 82
    ]
    static let africa: [Double] = [
        -30, -40, 60, -40, 60, 11.5, 43.4, 12.6, 32.6, 29.9, 32.4, 31.3, 29, 35, 27.5, 35.5, 26, 34.5, 20, 34.5,
        14, 35.3, 12.0, 36.0, 11.5, 37.5, 9, 37.6, -1, 37.0, -5.6, 35.9, -30, 35.9
    ]
    static let southAmerica: [Double] = [-30, -60, -30, 13, -74, 13, -77.2, 8.7, -77.9, 7.2, -85, 5, -95, -60]
    static let northAmerica: [Double] = [
        -180, 85, -32, 85, -30, 13, -74, 13, -77.2, 8.7, -77.9, 7.2, -85, 5, -180, 5
    ]
    static let oceania: [Double] = [112, -50, 190, -50, 190, 0, 141, 0, 141, -9.2, 112, -11]

    static let all = [europe, africa, southAmerica, northAmerica, oceania]
    /// Wider than the world: with every continent cut out of it, even-odd, what is left is Asia.
    static let world: [Double] = [-200, -85, 200, -85, 200, 85, -200, 85]

    /// The rings whose land a place at `lon`, `lat` may paint, and whether they are filled even-odd (Asia).
    static func area(lon: Double, lat: Double) -> (rings: [[Double]], evenOdd: Bool) {
        if let ring = all.first(where: { contains($0, lon: lon, lat: lat) }) { return ([ring], false) }
        return ([world] + all, true)
    }

    static func contains(_ ring: [Double], lon: Double, lat: Double) -> Bool {
        var inside = false
        var previous = ring.count - 2
        for index in stride(from: 0, to: ring.count - 1, by: 2) {
            let (x1, y1, x2, y2) = (ring[index], ring[index + 1], ring[previous], ring[previous + 1])
            if (y1 > lat) != (y2 > lat), lon < (x2 - x1) * (lat - y1) / (y2 - y1) + x1 { inside.toggle() }
            previous = index
        }
        return inside
    }
}
