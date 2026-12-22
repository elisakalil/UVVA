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
        guard !back.isEmpty, let facts = await identify(front + back) else { return false }
        return LabelCoverage.isCovered(facts)
    }

    func identify(_ lines: [LabelLine]) async -> LabelFacts? {
        guard !lines.isEmpty, let prepared = try? await catalog.load() else { return nil }
        let year = Calendar(identifier: .gregorian).component(.year, from: now())
        // The parser goes through the catalog's every grape and place: off the main actor, as the camera keeps going.
        return await Self.offMain {
            LabelParser.parse(LabelTextCleaner.clean(LabelText(Self.real(lines, prepared))),
                              vocabulary: prepared.vocabulary, currentYear: year, producers: prepared.producers,
                              raw: lines)
        }
    }

    func checkFront(_ lines: [LabelLine]) async -> FrontCheck? {
        guard !lines.isEmpty, let prepared = try? await catalog.load() else { return nil }
        let year = Calendar(identifier: .gregorian).component(.year, from: now())
        return await Self.offMain {
            // The lines parsed once, for every check.
            let raw = lines
            let lines = Self.real(lines, prepared)
            let text = LabelText(lines)
            let facts = LabelParser.parse(LabelTextCleaner.clean(text), vocabulary: prepared.vocabulary,
                                          currentYear: year, producers: prepared.producers, raw: raw)
            let hasSign = WineEvidence.hasLabelSign(text, facts: facts) || prepared.names.isNamed(in: lines)
            // CELLAR-R16f: the name and one field that proves a wine, whether or not the catalog knows it.
            let texts = NewNoteLiveChips.build(Self.onLabel(facts, text), provingLines: WineEvidence.provingLines(in: text))
            return FrontCheck(facts: facts, hasSign: hasSign,
                              isLabel: Self.isNamedWine(text, facts: facts, texts: texts), texts: texts)
        }
    }

    /// CELLAR-R16f: a name, a field that proves a wine, and two different texts to show for it: "Quinta do Vale" alone
    /// is one.
    nonisolated static func isNamedWine(_ text: LabelText, facts: LabelFacts, texts: [String]) -> Bool {
        // CELLAR-R17d: a name that is only its grape or its place is taken with its producer: the real one may not have
        // been read yet.
        facts.hasName && (facts.nameProof?.isStandIn != true
                            || (facts.producer != nil && facts.producerProof?.isGuess != true))
            && WineEvidence.hasProof(text, facts: facts) && texts.count >= NewNoteLiveChips.fewest
    }

    func sources(of texts: [String], in lines: [LabelLine]) async -> [String: String] {
        guard let prepared = try? await catalog.load() else { return [:] }
        let year = Calendar(identifier: .gregorian).component(.year, from: now())
        return await Self.offMain {
            let lines = Self.real(lines, prepared)
            let unseen = texts.filter { text in !lines.contains { ScanCalloutMatch.holds(text, in: $0.text) } }
            guard !unseen.isEmpty else { return [:] }
            var sources: [String: String] = [:]
            for line in lines where sources.count < unseen.count {
                let facts = LabelParser.parse(LabelText([line]), vocabulary: prepared.vocabulary, currentYear: year)
                let said = Set([facts.appellation, facts.region].compactMap { $0 } + facts.grapes)
                for text in unseen where sources[text] == nil && said.contains(text) { sources[text] = line.text }
            }
            return sources
        }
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
            // Every step that goes through the scan's frames or the catalog runs off the main actor: the screen's
            // sweep and progress line are drawn there, and froze while the label was put together and looked up.
            let prepared = try await catalog.load()
            let (read, text, changes) = await Self.offMain {
                let read = Self.merging(photos, backScan: backScan)
                // CELLAR-R17: only real words: misread ones put right to the catalog's, noise lines dropped.
                let (real, changes) = prepared.lexicon.filter(read.lines)
                // Allergens in every language, the nutrition table, codes and repeats say nothing of the wine.
                return (read, LabelTextCleaner.clean(LabelText(real)), changes)
            }
            var entry = LabelReadingLog.Entry(
                ocrFront: read.front.map(\.text), ocrBack: read.back.map(\.text),
                front: text.front.map(\.text),
                back: text.back.map(\.text), backConfidence: text.back.map(\.confidence),
                backScanFrames: backScan.flatMap { $0.frames > 0 ? $0.frames : nil },
                backScanSeconds: backScan?.seconds, backScanBlurred: backScan?.skippedFrames ?? 0,
                droppedLines: read.lines.count - text.lines.count,
                wordChanges: changes.map(\.text),
                export: LabelScanExport(front: photos.front, backPhoto: photos.back,
                                        frames: backScan?.readings ?? []))
            defer { log?.record(entry) }
            guard !text.isEmpty else { return .failed }
            let year = Calendar(identifier: .gregorian).component(.year, from: now())
            onStage(.wine)
            // The parser goes through the catalog's every grape and place.
            let (parsed, isWine, modelText) = await Self.offMain {
                let parsed = LabelParser.parse(text, vocabulary: prepared.vocabulary, currentYear: year,
                                               producers: prepared.producers, raw: read.lines)
                // CELLAR-R21a: judged before the catalog, whose wines grow with every scan, and before the model,
                // which makes a wine of anything. The allergens the cleaning dropped still count: "contém sulfitos".
                // The model's window is small: it gets the back label's surest lines, not all of them.
                // CELLAR-R16e: and a label's, not any text that names a wine.
                // CELLAR-R16f: what the scanner took as a wine from its front is one here too.
                let front = LabelText(text.front)
                let frontFacts = LabelParser.parse(front, vocabulary: prepared.vocabulary, currentYear: year,
                                                   producers: prepared.producers)
                let frontTexts = NewNoteLiveChips.build(Self.onLabel(frontFacts, front),
                                                        provingLines: WineEvidence.provingLines(in: front))
                let isWine = Self.isNamedWine(front, facts: frontFacts, texts: frontTexts)
                    || (WineEvidence.isWine(read, facts: parsed)
                        && (WineEvidence.isLabel(read, facts: parsed) || prepared.names.isNamed(in: read.lines)))
                return (parsed, isWine, LabelTextCleaner.forModel(text))
            }
            entry.parsed = parsed
            guard isWine else {
                entry.notWine = true
                return .notWine
            }
            let result = await structurer.structure(modelText)
            onStage(.catalog)
            // The catalog's 10 000 wines: their producers, their names, their maps.
            let local = await Self.offMain {
                var structured = result.facts
                // The model's grapes that are no grape ("var") never count.
                if let grapes = structured?.grapes { structured?.grapes = prepared.vocabulary.grapes(in: grapes) }
                // A temperature the label does not print is the model's guess.
                if let serving = structured?.serving, !ServingEvidence.isRead(serving, in: text.lines) {
                    structured?.serving = nil
                }
                // CELLAR-R17b: what the label prints, as the camera read it, comes first, every field of it: the
                // name, the producer, the grapes, the places, the vintage. The model only fills what the parser could
                // not tell (most often the notes, the pairings, the serving). Notes that name no aroma are noise; a
                // producer a letter off the catalog's is the catalog's.
                // CELLAR-R17c: the model's producer is weighed against the label's.
                let (read, model) = Self.weighing(parsed, structured, in: text)
                let facts = prepared.vocabulary.cleaning(read.filling(from: model))
                let match = LabelMatch.recognized(facts, in: prepared.index, words: prepared.nameWords)
                return (structured: structured, facts: facts, match: match)
            }
            entry.structured = local.structured
            entry.modelFailure = result.failure
            entry.modelContext = result.context
            let facts = local.facts
            let match = if let match = local.match { match } else { await catalog.publicMatch(for: facts) }
            entry.match = match?.wine.displayName
            entry.producerProof = match == nil ? facts.producerProof : nil
            entry.nameProof = match == nil ? facts.nameProof : nil
            let wine: Wine? = await Self.offMain {
                let wine: Wine
                if let match {
                    // A wine scanned before keeps none of the noise an older reading stored in it.
                    wine = prepared.vocabulary.cleaning(match.wine)
                } else if facts.hasName, let profile = ProfileEstimate.estimate(facts, in: prepared.wines) {
                    wine = ScannedWine.make(facts, profile: profile)
                } else {
                    return nil
                }
                // What the catalog says of the appellation read, for the certificate (CELLAR-R30).
                return prepared.vocabulary.describingAppellation(of: wine)
            }
            // CELLAR-R23a: no name, or nothing to draw the map from: the person completes it by hand.
            guard let wine else { return .incomplete(facts) }
            entry.pairingsFound = wine.pairings
            guard match == nil else { return .read(wine) }
            var doubts: Set<LabelDoubt> = []
            if facts.nameProof?.isGuess == true { doubts.insert(.name) }
            if facts.producerProof?.isGuess == true { doubts.insert(.producer) }
            return doubts.isEmpty ? .read(wine) : .readUnsure(wine, doubts)
        } catch {
            logger.error("Label reading failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    /// CELLAR-R17c: the parser's facts and the model's, their producers weighed: the same one from both is no longer a
    /// guess; the model's alone is one to confirm, and none at all when the label does not say it.
    nonisolated static func weighing(_ parsed: LabelFacts, _ structured: LabelFacts?,
                                     in text: LabelText) -> (LabelFacts, LabelFacts) {
        var parsed = parsed, model = structured ?? LabelFacts()
        let label = WineText.folded(text.lines.map(\.text).joined(separator: " "))
        // CELLAR-R17d: a name the label does not print is no name.
        if let name = model.name, !label.contains(WineText.folded(name)) { model.name = nil }
        // Either could be the name, and the model says the same one.
        if parsed.nameProof == .doubtful, WineText.tokens(model.name ?? "-") == WineText.tokens(parsed.name ?? "") {
            parsed.nameProof = .own
        }
        guard let producer = model.producer else { return (parsed, model) }
        let words = WineText.tokens(producer)
        if parsed.producer != nil {
            if parsed.producerProof?.isGuess == true, words == WineText.tokens(parsed.producer ?? "") {
                parsed.producerProof = nil
            }
        } else if words.isEmpty || words == WineText.tokens(parsed.name ?? "")
                    || !label.contains(WineText.folded(producer)) {
            model.producer = nil
        } else {
            model.producerProof = .likely
        }
        return (parsed, model)
    }

    /// The facts with only a producer the label itself says: a brand's, from the catalog, has no line to point at.
    nonisolated static func onLabel(_ facts: LabelFacts, _ text: LabelText) -> LabelFacts {
        var facts = facts
        if let producer = facts.producer,
           !Set(WineText.tokens(producer)).isSubset(of: text.lines.flatMap { WineText.tokens($0.text) }) {
            facts.producer = nil
        }
        return facts
    }

    func suggestPairings(for wine: Wine) async -> [String] {
        let enriched = await pairer.enriching(wine)
        log?.recordPairings(enriched.suggestion)
        return enriched.suggestion?.pairings ?? []
    }

    /// The back label as the scan read it, with the back photo as one frame more: its sharp still often reads the
    /// small print the video blurs. Without a scan, the photos' text as it is.
    nonisolated static func merging(_ text: LabelText, backScan: LabelScan?) -> LabelText {
        guard var scan = backScan, scan.frames > 0 else { return text }
        scan.add(text.back)
        return LabelText(text.front + scan.lines(side: .back))
    }

    /// Work that goes through the scan's frames or the whole catalog, off the main actor.
    /// CELLAR-R17: the lines with only real words (`LabelLexicon`).
    private nonisolated static func real(_ lines: [LabelLine], _ prepared: LabelCatalogCache.Prepared) -> [LabelLine] {
        prepared.lexicon.filter(lines).lines
    }

    private static func offMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await Task.detached(priority: .userInitiated, operation: work).value
    }
}
