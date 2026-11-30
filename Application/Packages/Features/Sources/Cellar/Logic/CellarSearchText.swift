import Core
import Foundation

/// "Search your cellar" looks in the wine's name, producer, region and grapes, ignoring case and accents, and forgives
/// a typo: with nothing as typed, it offers the closest wines (CELLAR-R11, R12).
enum CellarSearchText {
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func search(_ entries: [CellarEntry], query: String) -> FuzzySearch.Results<CellarEntry> {
        guard !fold(query).isEmpty else { return FuzzySearch.Results(items: [], isApproximate: false) }
        return FuzzySearch.search(entries, query: query) { [$0.name, $0.producer, $0.region ?? ""] + $0.grapes }
    }
}
