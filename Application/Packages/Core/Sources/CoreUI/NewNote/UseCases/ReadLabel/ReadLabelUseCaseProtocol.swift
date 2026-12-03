import Core
import Foundation

@MainActor
protocol ReadLabelUseCaseProtocol {
    /// The front photo's lines, read as soon as it is taken, while the back label is scanned (CELLAR-R17); nil when
    /// it could not be read, for the reading to try again.
    func readFront(_ photo: Data) async -> [LabelLine]?
    /// Whether the label as read so far (the front's lines and the back label's lines the scan is sure of) already
    /// says what the reading needs from it (`LabelCoverage`): the scan can then stop as soon as the label has passed.
    func covers(front: [LabelLine], back: [LabelLine]) async -> Bool
    /// "Reading your label" (CELLAR-R17): the two photos read on the phone and looked up in the catalog. `frontLines`,
    /// the front already read, spares reading it again. `backScan`, the back label read frame after frame, decides how
    /// sure each of its lines is; the back photo is one more frame. `onStage` hears each step as it starts, for the
    /// camera to show.
    func execute(front: Data, frontLines: [LabelLine]?, back: Data, backScan: LabelScan?,
                 onStage: @MainActor (LabelReadStage) -> Void) async -> LabelReadResult
    /// The dishes the model on the phone adds to a wine read, asked once the note shows it: none of them already in
    /// its pairings, and none when it has enough.
    func suggestPairings(for wine: Wine) async -> [String]
}

extension ReadLabelUseCaseProtocol {
    func execute(front: Data, back: Data, backScan: LabelScan?) async -> LabelReadResult {
        await execute(front: front, frontLines: nil, back: back, backScan: backScan, onStage: { _ in })
    }
}
