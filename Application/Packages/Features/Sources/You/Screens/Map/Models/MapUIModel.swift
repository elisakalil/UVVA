import Core
import Foundation
import Match

/// Map (YOU-R09 to R13).
struct MapUIModel: Equatable {
    var historyTitle = String(localized: "Over time", bundle: .module)

    var map: PalateMap
    /// The axes drawn strong on the chart (QUIZ-R16).
    var highlighted: [PalateAxis]
    /// "Acidity · Fruit · Body", on the shared card (YOU-R12).
    var dominantPhrase: String
    var readings: [MapReadingRow]
    var snapshots: [SnapshotUIModel]
    /// "Your last wine raised your tannin." after a rating.
    var lastChange: String?
    var narrative: String
    var likedGrapes: [String]

    var initialMapText = String(localized: "Initial map", bundle: .module)

    /// The net change of each axis from the first point of the line to the last, as the map is shown.
    var historyDeltas: [MapDeltaRow] {
        guard let first = snapshots.first, let last = snapshots.last else { return [] }
        let totals = MapEvolution.deltas(from: first.map, to: last.map)
        return PalateAxis.allCases.compactMap { axis in
            guard let total = totals[axis], abs(total) >= AxisChange.threshold else { return nil }
            return MapDeltaRow(axis: axis, value: total)
        }
    }

    /// How far the largest move on the history radar is drawn, as a share of the radar's radius.
    static let historyLargestMove = 0.25
    /// The most a move is magnified.
    static let historyMaximumZoom = 10.0

    /// The history radar. The last point is the current map, drawn exactly as at the top; every earlier point is
    /// drawn away from it by one factor shared by all axes and points, so the moves keep their proportions and stay
    /// visible however small. The factor never pushes a point off the radar.
    var historyChartValues: [[Double]] {
        let measurements = snapshots.map(\.map.chartValues)
        guard let latest = measurements.last else { return [] }
        let zoom = Self.historyZoom(measurements, around: latest)
        return measurements.map { values in
            values.indices.map { axis in latest[axis] + (values[axis] - latest[axis]) * zoom }
        }
    }

    /// One factor for every axis: large enough that the largest move shows, small enough to stay within 0...1.
    static func historyZoom(_ measurements: [[Double]], around latest: [Double]) -> Double {
        var largest = 0.0
        var limit = historyMaximumZoom
        for values in measurements {
            for axis in values.indices {
                let move = values[axis] - latest[axis]
                guard abs(move) > 0.000001 else { continue }
                largest = max(largest, abs(move))
                let room = move > 0 ? 1 - latest[axis] : latest[axis]
                limit = min(limit, room / abs(move))
            }
        }
        guard largest > 0 else { return 1 }
        return max(1, min(historyLargestMove / largest, limit))
    }
}
