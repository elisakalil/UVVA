import Core
import Foundation

/// How much of an axis a map asks for, in three bands of the displayed level (QUIZ-R05): little (0 to 3), in measure
/// (4 to 6) or clearly marked (7 to 9). The phrases of Compatibility and the group table read it (FRI-R12, R19).
public enum AxisBand: Int, Comparable, Sendable {
    case low, middle, high

    public init(level: Int) {
        self = level <= 3 ? .low : level <= 6 ? .middle : .high
    }

    /// The band of an axis of a map, from its position on the ruler (QUIZ-R04a).
    public init(_ map: PalateMap, _ axis: PalateAxis) {
        self.init(level: MapReading.level(map, axis))
    }

    public static func < (lhs: AxisBand, rhs: AxisBand) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// An axis where everyone at the table asks for the same band, close together (FRI-R12, R19): "tannin in measure".
public struct AxisAgreement: Equatable, Sendable {
    public let axis: PalateAxis
    public let band: AxisBand
    /// From the lowest to the highest reading, in position on the ruler.
    public let gap: Double

    public init(axis: PalateAxis, band: AxisBand, gap: Double) {
        self.axis = axis
        self.band = band
        self.gap = gap
    }
}
