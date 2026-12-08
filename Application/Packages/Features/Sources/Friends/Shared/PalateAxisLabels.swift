import Core
import Match

/// The axis names around a chart, in chart order.
enum PalateAxisLabels {
    static var all: [String] { PalateAxis.allCases.map(\.localizedLabel) }
}
