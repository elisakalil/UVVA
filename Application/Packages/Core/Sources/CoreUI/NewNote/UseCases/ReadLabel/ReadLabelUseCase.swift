import Core
import Foundation
import Match
import OSLog

/// CELLAR-R17: the text of the photos (Vision), sorted by the model on the phone when there is one, filled in by the
/// parser, then looked up in the catalog on the phone, and in the public catalog when the phone does not have it
/// (the only step that needs a network, and one the reading does without). A catalog wine gains what the label adds to it; a wine
/// the catalog does not have is made from what was read, once there is a name and something to draw its map from. The
/// front is read as soon as it is taken, while the back label is scanned; the model adds its dishes once the note shows
/// the wine, not before.
@MainActor
struct ReadLabelUseCase: ReadLabelUseCaseProtocol {
    let reader: any LabelReading
    let structurer: any LabelStructuring
    let pairer: any PairingSuggesting
    let catalog: LabelCatalogCache
    let now: () -> Date
    /// Where each step of the reading is written down, in debug builds.
    let log: LabelReadingLog?
    private let logger = Logger(subsystem: "app.uvva", category: "cellar")

    init(reader: any LabelReading, structurer: any LabelStructuring, pairer: any PairingSuggesting,
         catalog: LabelCatalogCache, now: @escaping () -> Date, log: LabelReadingLog? = nil) {
        self.reader = reader
        self.structurer = structurer
        self.pairer = pairer
        self.catalog = catalog
        self.now = now
        self.log = log
    }

    func readFront(_ photo: Data) async -> [LabelLine]? {
        do {
            return try await reader.lines(in: photo, side: .front)
        } catch {
            logger.error("Front label not read: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    func covers(front: [LabelLine], back: [LabelLine]) async -> Bool {
        guard !back.isEmpty, let prepared = try? await catalog.load() else { return false }
        let vocabulary = prepared.vocabulary
        let year = Calendar(identifier: .gregorian).component(.year, from: now())
        // The parser goes through the catalog's every grape and place: off the main actor, as the camera keeps going.
        return await Task.detached(priority: .userInitiated) {
            let text = LabelTextCleaner.clean(LabelText(front + back))
            return LabelCoverage.isCovered(LabelParser.parse(text, vocabulary: vocabulary, currentYear: year))
        }.value
    }

    func execute(front: Data, frontLines: [LabelLine]?, back: Data, backScan: LabelScan?,
                 onStage: @MainActor (LabelReadStage) -> Void) async -> LabelReadResult {
        do {
            onStage(.text)
            let photos = if let frontLines {
                LabelText(frontLines + (try await reader.lines(in: back, side: .back)))
            } else {
                try await reader.read(front: front, back: back)
            }
            let read = Self.merging(photos, backScan: backScan)
            // Allergens in every language, the nutrition table, codes and repeats say nothing of the wine.
            let text = LabelTextCleaner.clean(read)
            var entry = LabelReadingLog.Entry(
                front: text.front.map(\.text),
                back: text.back.map(\.text), backConfidence: text.back.map(\.confidence),
                backScanFrames: backScan.flatMap { $0.frames > 0 ? $0.frames : nil },
                backScanSeconds: backScan?.seconds, backScanBlurred: backScan?.skippedFrames ?? 0,
                droppedLines: read.lines.count - text.lines.count,
                export: LabelScanExport(front: photos.front, backPhoto: photos.back,
                                        frames: backScan?.readings ?? []))
            defer { log?.record(entry) }
            guard !text.isEmpty else { return .failed }
            let prepared = try await catalog.load()
            let year = Calendar(identifier: .gregorian).component(.year, from: now())
            onStage(.wine)
            let parsed = LabelParser.parse(text, vocabulary: prepared.vocabulary, currentYear: year)
            entry.parsed = parsed
            // CELLAR-R21a: judged before the catalog, whose wines grow with every scan, and before the model, which
            // makes a wine of anything. The allergens the cleaning dropped still count: "contém sulfitos".
            guard WineEvidence.isWine(read, facts: parsed) else {
                entry.notWine = true
                return .notWine
            }
            // The model's window is small: it gets the back label's surest lines, not all of them.
            let result = await structurer.structure(LabelTextCleaner.forModel(text))
            var structured = result.facts
            // A temperature the label does not print is the model's guess.
            if let serving = structured?.serving, !ServingEvidence.isRead(serving, in: text.lines) {
                structured?.serving = nil
            }
            entry.structured = structured
            entry.modelFailure = result.failure
            entry.modelContext = result.context
            // Notes that name no aroma are noise; a producer a letter off the catalog's is the catalog's.
            let facts = prepared.vocabulary.cleaning(structured?.filling(from: parsed) ?? parsed)
            onStage(.catalog)
            let wine: Wine
            if let match = LabelMatch.best(for: facts, in: prepared.index), match.isConfident {
                entry.match = match.wine.displayName
                // A wine scanned before keeps none of the noise an older reading stored in it.
                wine = prepared.vocabulary.cleaning(match.wine)
            } else if let match = await catalog.publicMatch(for: facts) {
                entry.match = match.wine.displayName
                wine = prepared.vocabulary.cleaning(match.wine)
            } else if facts.hasName, let profile = ProfileEstimate.estimate(facts, in: prepared.wines) {
                wine = ScannedWine.make(facts, profile: profile)
            } else {
                // CELLAR-R23a: no name, or nothing to draw the map from: the person completes it by hand.
                return .incomplete(facts)
            }
            entry.pairingsFound = wine.pairings
            // What the catalog says of the appellation read, for the certificate (CELLAR-R30).
            return .read(prepared.vocabulary.describingAppellation(of: wine))
        } catch {
            logger.error("Label reading failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    func suggestPairings(for wine: Wine) async -> [String] {
        let enriched = await pairer.enriching(wine)
        log?.recordPairings(enriched.suggestion)
        return enriched.suggestion?.pairings ?? []
    }

    /// The back label as the scan read it, with the back photo as one frame more: its sharp still often reads the
    /// small print the video blurs. Without a scan, the photos' text as it is.
    static func merging(_ text: LabelText, backScan: LabelScan?) -> LabelText {
        guard var scan = backScan, scan.frames > 0 else { return text }
        scan.add(text.back)
        return LabelText(text.front + scan.lines(side: .back))
    }
}
