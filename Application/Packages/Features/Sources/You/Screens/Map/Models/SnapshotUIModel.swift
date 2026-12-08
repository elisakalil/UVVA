import Core
import Foundation

/// The map and its axis changes after one wine rating, or the map the Quiz drew, where the line starts (YOU-R10).
struct SnapshotUIModel: Equatable {
    var date: Date
    var map: PalateMap
    var deltas: [MapDeltaRow]
    /// The map the Quiz drew: it changed nothing, so it has no deltas.
    var isInitial = false
}
