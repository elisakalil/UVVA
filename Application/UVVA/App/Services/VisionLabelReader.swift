import Core
import Foundation
import Vision

/// Reads the text of each label photo on the phone with Vision (CELLAR-R17): no network, no cost.
struct VisionLabelReader: LabelReading {
    /// The languages of the labels UVVA expects, as Vision names them.
    static let languages = ["pt-PT", "pt-BR", "en-US", "fr-FR", "it-IT", "es-ES", "de-DE"]

    func lines(in photo: Data, side: LabelSide) async throws -> [LabelLine] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let supported = Set(request.supportedRecognitionLanguages.map(\.maximalIdentifier))
        request.recognitionLanguages = Self.languages
            .map { Locale.Language(identifier: $0) }
            .filter { supported.contains($0.maximalIdentifier) }
        // CELLAR-R17: the catalog's names, spelled as the catalog does.
        if let words = LabelLexiconStore.shared.current?.customWords, !words.isEmpty {
            request.customWords = words
        }
        let observations = try await request.perform(on: photo)
        return observations.compactMap { observation in
            // The recognizer's other candidates: the one with real words may be right (`LabelLexicon`).
            let candidates = observation.topCandidates(3)
            guard let best = candidates.first else { return nil }
            return LabelLine(best.string, side: side, confidence: Double(best.confidence),
                             visionBox: observation.boundingBox.cgRect,
                             alternatives: candidates.dropFirst().map(\.string))
        }
    }
}
