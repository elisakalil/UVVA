import Core
import Foundation

/// What the last label reading saw at each step (CELLAR-R17): the lines Vision read on each side, what the parser
/// and the model on the phone made of them, and the catalog's answer. Shown at the foot of the note in debug
/// builds, to see why a label gave little.
@MainActor
final class LabelReadingLog {
    struct Entry: Equatable {
        /// What the OCR gave on each side, before any cleaning: the "OCR data" table of the note.
        var ocrFront: [String] = []
        var ocrBack: [String] = []
        var front: [String] = []
        var back: [String] = []
        /// How sure the reading is of each back line, 0...1, in the same order.
        var backConfidence: [Double] = []
        /// The video frames the back label was scanned in; nil for a photo alone.
        var backScanFrames: Int?
        /// How long the scan ran, and the frames it left out as blurred: with the frames, how many it read a second.
        var backScanSeconds: Double?
        var backScanBlurred = 0
        /// The lines left out as saying nothing of the wine: allergens, nutrition, codes, repeats.
        var droppedLines = 0
        /// CELLAR-R17: the words put right and the lines dropped as noise ("ARRAIOLQS → ARRAIOLOS", "✕ ¥ ilt").
        var wordChanges: [String] = []
        /// What the camera gave, frame by frame, to replay the reading in a test.
        var export: LabelScanExport?
        var parsed: LabelFacts?
        /// Nil when the model gave nothing; `modelFailure` says why.
        var structured: LabelFacts?
        var modelFailure: String?
        /// "iOS 26.1 · pt-PT · language supported".
        var modelContext: String?
        /// The catalog wine the label was taken for, if any.
        var match: String?
        /// CELLAR-R17c: how the producer read was told; nil with a catalog wine.
        var producerProof: ProducerProof?
        /// CELLAR-R17d: how the name was told; nil with a catalog wine.
        var nameProof: NameProof?
        /// The pairings of the wine before the model was asked: the catalog's and the label's.
        var pairingsFound: [String] = []
        /// What the model added to them; nil when it was not asked.
        var pairingSuggestion: PairingSuggestionResult?
        /// The model is asked once the note shows the wine: until then, there is no answer to give.
        var pairingsAsked = false
        /// Nothing read said wine (CELLAR-R21a): the reading stopped after the parser.
        var notWine = false
    }

    private(set) var last: Entry?

    func record(_ entry: Entry) { last = entry }

    /// What the model added to the last reading's pairings, asked once the note showed the wine.
    func recordPairings(_ suggestion: PairingSuggestionResult?) {
        last?.pairingSuggestion = suggestion
        last?.pairingsAsked = true
    }

    /// The entry as plain text, one part under another.
    static func text(_ entry: Entry) -> String {
        var parts: [String] = []
        parts.append("FRONT · \(entry.front.count) lines\n" + lines(entry.front))
        let scan = (entry.backScanFrames.map { " · scanned in \($0) frames" + scanPace(entry, frames: $0) } ?? "")
            + (entry.droppedLines > 0 ? " · \(entry.droppedLines) left out" : "")
        let back = entry.back.enumerated().map { index, line in
            entry.backConfidence.indices.contains(index)
                ? String(format: "%.2f  ", entry.backConfidence[index]) + line : line
        }
        parts.append("BACK · \(entry.back.count) lines\(scan)\n" + lines(back))
        parts.append("PARSER\n" + (entry.parsed.map(facts) ?? "—"))
        if entry.notWine {
            parts.append("NOT A WINE\nNo grape, no word for wine, no “% vol”, too few other signs: neither the model nor the catalog was asked.")
            return parts.joined(separator: "\n\n")
        }
        let model = entry.structured.map(facts) ?? "No answer: \(entry.modelFailure ?? "no reason given.")"
        parts.append("ON-DEVICE MODEL\n" + [entry.modelContext, model].compactMap { $0 }.joined(separator: "\n"))
        parts.append("CATALOG\n" + (entry.match.map { "Taken for \($0)" } ?? "No confident match: the wine is made from what was read."))
        if entry.match != nil || !entry.pairingsFound.isEmpty || entry.pairingsAsked {
            parts.append("PAIRINGS\n" + pairings(found: entry.pairingsFound, suggestion: entry.pairingSuggestion,
                                                  asked: entry.pairingsAsked))
        }
        return parts.joined(separator: "\n\n")
    }

    /// " in 3.2 s (4.1 a second, 2 blurred)": whether the camera read frames fast enough for the scan to stop soon.
    private static func scanPace(_ entry: Entry, frames: Int) -> String {
        guard let seconds = entry.backScanSeconds, seconds > 0 else { return "" }
        let read = Double(frames + entry.backScanBlurred) / seconds
        let blurred = entry.backScanBlurred > 0 ? ", \(entry.backScanBlurred) blurred" : ""
        return String(format: " in %.1f s (%.1f a second", seconds, read) + blurred + ")"
    }

    /// "Found: …", then what the model added or why it added nothing.
    private static func pairings(found: [String], suggestion: PairingSuggestionResult?, asked: Bool) -> String {
        let model: String
        if !asked {
            model = "Model not asked yet."
        } else if let suggestion, !suggestion.pairings.isEmpty {
            model = "Added by the model: " + suggestion.pairings.joined(separator: ", ")
        } else if let suggestion {
            model = "Model added nothing: \(suggestion.failure ?? "no reason given.")"
        } else {
            model = "Model not asked: the wine has enough pairings."
        }
        return "Found: \(list(found) ?? "—")\n" + model
    }

    private static func lines(_ lines: [String]) -> String {
        lines.isEmpty ? "—" : lines.joined(separator: "\n")
    }

    private static func facts(_ facts: LabelFacts) -> String {
        let rows: [(String, String?)] = [
            ("name", facts.name), ("name proof", facts.nameProof?.rawValue), ("producer", facts.producer), ("producer proof", facts.producerProof?.rawValue), ("vintage", facts.vintage.map(String.init)),
            ("type", facts.type), ("appellation", facts.appellation), ("region", facts.region),
            ("country", facts.country), ("grapes", list(facts.grapes)),
            ("alcohol", facts.alcohol.map { "\($0)%" }), ("notes", list(facts.notes)),
            ("pairings", list(facts.pairings)),
            ("serving", facts.serving.map { "\($0.lowerBound)–\($0.upperBound) °C" }),
            ("designation", facts.designation), ("awards", list(facts.awards.map(\.text))),
            ("oak", facts.oakAging?.rawValue), ("woods", list(facts.oakWoods))
        ]
        return rows.map { "\($0.0): \($0.1 ?? "—")" }.joined(separator: "\n")
    }

    private static func list(_ values: [String]) -> String? {
        values.isEmpty ? nil : values.joined(separator: ", ")
    }
}
