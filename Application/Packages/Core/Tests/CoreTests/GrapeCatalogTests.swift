import Foundation
import Testing
@testable import Core

struct GrapeCatalogTests {
    @Test func resolvesNormalizedAliasesAndKeepsUnpublishedProfiles() throws {
        let catalog = try decode("""
        [
          {"id":"tempranillo","name":"Tempranillo","title":"Tempranillo",
           "aliases":["Aragonez","Tinta Roriz"],"paragraphs":["Perfil"]},
          {"id":"marquinhas","name":"Marquinhas","title":"Marquinhas","aliases":[],"paragraphs":null}
        ]
        """)
        #expect(catalog.profile(named: " ÁRAGONEZ ")?.id == "tempranillo")
        #expect(catalog.profile(named: "Tinta    Roriz")?.paragraphs == ["Perfil"])
        #expect(catalog.profile(named: "Marquinhas")?.id == "marquinhas")
        #expect(catalog.profile(named: "Marquinhas")?.paragraphs == nil)
        #expect(catalog.profile(named: "Missing") == nil)
    }

    @Test func preservesExactNamesAndRejectsAmbiguousAliases() throws {
        let catalog = try decode("""
        [
          {"id":"a","name":"Listan Negro","title":"Listan Negro","aliases":["Negro"]},
          {"id":"b","name":"Listán Negro","title":"Listán Negro","aliases":["Negro"]}
        ]
        """)
        #expect(catalog.profile(named: "Listan Negro")?.id == "a")
        #expect(catalog.profile(named: "Listán Negro")?.id == "b")
        #expect(catalog.profile(named: "Negro") == nil)
    }

    @Test func rejectsInvalidPublishedContent() {
        #expect(throws: DecodingError.self) {
            try decode("""
            [{"id":"a","name":"A","title":"A","aliases":[],"paragraphs":[" "]}]
            """)
        }
    }

    private func decode(_ grapes: String) throws -> GrapeCatalog {
        try JSONDecoder().decode(GrapeCatalog.self, from: Data("{\"grapes\":\(grapes)}".utf8))
    }
}
