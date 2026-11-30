import Foundation
import Testing
@testable import CatalogRobot

struct CatalogTranslationTests {
    @Test func cachesSuccessfulVariantsAndRetriesMissingOnes() async throws {
        let sources: Set<String> = ["Beef", "Cereja", "Serve at 12 °C."]
        let known = ["Beef": CatalogTranslation(portuguese: "Carne bovina", english: "Beef")]
        let first = try await CatalogTranslationUpdate.refresh(sources: sources, known: known, cached: [:],
            using: { batch in
                #expect(batch == ["Cereja", "Serve at 12 °C."])
                return [
                    "Cereja": CatalogTranslation(portuguese: "Cereja", english: "Cherry"),
                    "Serve at 12 °C.": CatalogTranslation(portuguese: "Sirva a 13 °C.", english: "Serve at 12 °C.")
                ]
            }, log: { _ in })
        #expect(first["Cereja"]?.english == "Cherry")
        #expect(first["Serve at 12 °C."]?.portuguese == nil)

        let second = try await CatalogTranslationUpdate.refresh(sources: sources, known: known, cached: first,
            using: { batch in
                #expect(batch == ["Serve at 12 °C."])
                return ["Serve at 12 °C.": CatalogTranslation(portuguese: "Sirva a 12 °C.")]
            }, log: { _ in })
        #expect(second["Serve at 12 °C."] == CatalogTranslation(portuguese: "Sirva a 12 °C.", english: "Serve at 12 °C."))
    }

    @Test func keepsCacheOnProviderFailureAndReadsLegacyState() async throws {
        let state = try JSONDecoder().decode(RobotState.self, from: Data(#"{"entries":{},"published":{}}"#.utf8))
        #expect(state.translations == nil)
        let cached = ["Pear": CatalogTranslation(portuguese: "Pera", english: "Pear")]
        let result = try await CatalogTranslationUpdate.refresh(sources: ["Pear", "Figo"], known: [:], cached: cached,
            using: { _ in throw URLError(.notConnectedToInternet) }, log: { _ in })
        #expect(result == cached)
    }

    @Test func servingTemplateUsesConfirmedTemperature() {
        let text = CatalogTranslationUpdate.servingText(for: .init(min: 10, max: 12))
        #expect(text?.source == "Serve at 10–12 °C.")
        #expect(text?.portuguese == "Sirva a 10–12 °C.")
        #expect(CatalogTranslationUpdate.servingText(for: .init(min: 12, max: 10)) == nil)
    }
}
