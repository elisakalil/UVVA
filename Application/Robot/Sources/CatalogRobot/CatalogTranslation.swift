import Core
import Foundation

public struct CatalogTranslation: Codable, Equatable, Sendable {
    public var portuguese: String?
    public var english: String?

    public init(portuguese: String? = nil, english: String? = nil) {
        self.portuguese = portuguese
        self.english = english
    }
}

public typealias CatalogTranslator = @Sendable ([String]) async throws -> [String: CatalogTranslation]

enum CatalogTranslationUpdate {
    static func sourceTexts(in catalog: [CatalogWineData]) -> Set<String> {
        Set(catalog.flatMap { wine in
            wine.pairings + [wine.note, wine.howToServe, wine.originInsight, wine.appellationInsight].compactMap { $0 }
        }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }

    static func refresh(sources: Set<String>, known: [String: CatalogTranslation],
                        cached: [String: CatalogTranslation], using translator: CatalogTranslator?,
                        log: @Sendable (String) -> Void) async throws -> [String: CatalogTranslation] {
        var results = cached
        let pending = sources.subtracting(known.keys).sorted().filter {
            results[$0]?.portuguese == nil || results[$0]?.english == nil
        }
        guard let translator else { return results }
        for batch in pending.chunked(into: 16) {
            try Task.checkCancellation()
            do {
                let translated = try await translator(batch)
                for source in batch {
                    guard let translation = translated[source] else { continue }
                    var entry = results[source] ?? CatalogTranslation()
                    entry.portuguese = entry.portuguese ?? valid(translation.portuguese, for: source)
                    entry.english = entry.english ?? valid(translation.english, for: source)
                    if entry.portuguese != nil || entry.english != nil { results[source] = entry }
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                log("Catalog translator unavailable; remaining texts will be retried on the next run.")
                break
            }
        }
        return results
    }

    private static func valid(_ value: String?, for source: String) -> String? {
        guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let digits = CharacterSet.decimalDigits
        guard source.unicodeScalars.filter(digits.contains) == text.unicodeScalars.filter(digits.contains) else {
            return nil
        }
        return text
    }

    private struct Region: Hashable {
        let country: String
        let name: String

        init?(_ wine: CatalogWineData) {
            guard let country = wine.country, !country.isEmpty, let region = wine.region, !region.isEmpty else {
                return nil
            }
            self.country = country
            self.name = region
        }
    }

    /// Reuses only unambiguous descriptions already present in the editorial seed.
    static func fillOriginInsights(in catalog: inout [CatalogWineData], from seed: [CatalogWineData]) {
        var descriptions: [Region: Set<String>] = [:]
        for wine in seed {
            guard let region = Region(wine), let insight = wine.originInsight, !insight.isEmpty else { continue }
            descriptions[region, default: []].insert(insight)
        }
        for index in catalog.indices where catalog[index].originInsight == nil {
            guard let region = Region(catalog[index]), let matches = descriptions[region], matches.count == 1 else {
                continue
            }
            catalog[index].originInsight = matches.first
        }
    }

    /// Shared editorial template for a confirmed temperature, with an exact bilingual variant.
    static func servingText(for serving: CatalogWineData.Serving) -> (source: String, portuguese: String)? {
        guard serving.min <= serving.max else { return nil }
        let temperature = serving.min == serving.max ? "\(serving.min) °C" : "\(serving.min)–\(serving.max) °C"
        return ("Serve at \(temperature).", "Sirva a \(temperature).")
    }
}
