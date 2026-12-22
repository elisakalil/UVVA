import Foundation
import Testing
@testable import Core

/// ARCHITECTURE §4.7: the label catalog opens from a file, the same as built from the wines.
struct LabelCatalogPackTests {
    private let wines = [
        Wine(id: "a", name: "Pouca Roupa Tinto", producer: "João Portugal Ramos", type: "Red",
             origin: "Vinho Regional Alentejano, Alentejo, Portugal", region: "Alentejo", country: "Portugal",
             grapes: ["Aragonez"], profile: PalateMap([:])),
        Wine(id: "b", name: "Colossal Reserva", producer: "Casa Santos Lima", type: "Red",
             origin: "Lisboa, Portugal", region: "Lisboa", country: "Portugal", grapes: ["Syrah"],
             profile: PalateMap([:]))
    ]

    @Test func aPack_opensToTheSameWinesAndVocabulary() throws {
        let pack = LabelCatalogPack(revision: "r1", wines: wines)
        let opened = try #require(LabelCatalogPack.decoded(try pack.encoded()))
        let built = LabelVocabulary(wines: wines)
        #expect(opened.revision == "r1")
        #expect(opened.wines.map(\.wine.id) == ["a", "b"])
        #expect(opened.wines.map(\.wine.name) == wines.map(\.name))
        #expect(opened.vocabulary.producers == built.producers)
        #expect(opened.vocabulary.grapeTypes == built.grapeTypes)
        #expect(opened.vocabulary.regionCountries == built.regionCountries)
        #expect(opened.vocabulary.appellationTypes == built.appellationTypes)
    }

    @Test func dataThatIsNotAPack_opensToNothing() {
        #expect(LabelCatalogPack.decoded(Data("not a pack".utf8)) == nil)
    }

    @Test func aPackOfAnotherFormat_isIgnored() throws {
        var pack = LabelCatalogPack(revision: "r1", wines: wines)
        pack.format = LabelCatalogPack.format + 1
        #expect(LabelCatalogPack.decoded(try pack.encoded()) == nil)
    }
}
