import Core
import Foundation

/// CELLAR-R16b, R16e, R16f: what one round of the front's lines says, read once: the facts, a sign of a label for
/// "Reading…", whether it gives the name and a field that proves a wine, and the texts to show on the label.
struct FrontCheck: Sendable {
    var facts: LabelFacts
    var hasSign: Bool
    var isLabel: Bool
    var texts: [String]
}

@MainActor
protocol ReadLabelUseCaseProtocol {
    /// The front photo's lines, read as soon as it is taken, while the back label is scanned (CELLAR-R17); nil when
    /// it could not be read, for the reading to try again.
    func readFront(_ photo: Data) async -> [LabelLine]?
    /// Whether the label as read so far (the front's lines and the back label's lines the scan is sure of) already
    /// says what the reading needs from it (`LabelCoverage`): the scan can then stop as soon as the label has passed.
    func covers(front: [LabelLine], back: [LabelLine]) async -> Bool
    /// What the label as read so far says, while the camera records (CELLAR-R16b): the name, the place, the
    /// vintage, the grapes and the alcohol, shown as they are found. Nil when the catalog is not ready.
    func identify(_ lines: [LabelLine]) async -> LabelFacts?
    /// CELLAR-R16f: the lines hold a field that proves a wine (`WineEvidence.hasProof`).
    func isLabel(_ lines: [LabelLine]) async -> Bool
    /// CELLAR-R16e: one sign of a wine label at least (`WineEvidence.hasLabelSign`), for "Reading… hold steady".
    func hasLabelSign(_ lines: [LabelLine]) async -> Bool
    /// All of the front's checks on one reading of its lines; nil when the catalog is not ready.
    func checkFront(_ lines: [LabelLine]) async -> FrontCheck?
    /// The printed line each text comes from, for those the label writes another way ("Toscana" for "Tuscany"), so
    /// that each can be pointed at; none for the texts the lines hold as they are.
    func sources(of texts: [String], in lines: [LabelLine]) async -> [String: String]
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
    func identify(_ lines: [LabelLine]) async -> LabelFacts? { nil }
    func isLabel(_ lines: [LabelLine]) async -> Bool { true }
    func hasLabelSign(_ lines: [LabelLine]) async -> Bool { true }
    func sources(of texts: [String], in lines: [LabelLine]) async -> [String: String] { [:] }

    /// The checks one after the other, for a reader that does not read the lines once for all of them.
    func checkFront(_ lines: [LabelLine]) async -> FrontCheck? {
        let hasSign = await hasLabelSign(lines)
        guard let facts = await identify(lines) else { return nil }
        let isLabel = if facts.hasName { await isLabel(lines) } else { false }
        return FrontCheck(facts: facts, hasSign: hasSign, isLabel: isLabel, texts: NewNoteLiveChips.build(facts))
    }

    func execute(front: Data, back: Data, backScan: LabelScan?) async -> LabelReadResult {
        await execute(front: front, frontLines: nil, back: back, backScan: backScan, onStage: { _ in })
    }
}
