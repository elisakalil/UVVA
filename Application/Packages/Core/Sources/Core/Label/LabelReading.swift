import Foundation

/// Reads the text of the label photos on the phone (CELLAR-R17), implemented by the app with Vision. Each photo is
/// read on its own: the front as soon as it is taken, while the back label is scanned.
public protocol LabelReading: Sendable {
    /// The lines of one label photo.
    func lines(in photo: Data, side: LabelSide) async throws -> [LabelLine]
}

public extension LabelReading {
    /// Both photos, read at the same time.
    func read(front: Data, back: Data) async throws -> LabelText {
        async let frontLines = lines(in: front, side: .front)
        async let backLines = lines(in: back, side: .back)
        return LabelText(try await frontLines + backLines)
    }
}
