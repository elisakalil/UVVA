import Core
import Foundation
import Testing

struct CellarEntryWineTests {
    private func entry(id: String = "ravasqueira-ponto-forte-2024", vintage: Int? = 2024,
                       grapes: [String] = []) -> CellarEntry {
        CellarEntry(id: id, name: "Ponto Forte", producer: "Ravasqueira", vintage: vintage, type: "Red",
                    grapes: grapes, status: .tasted, verdict: .yes, createdAt: Date(timeIntervalSince1970: 0))
    }

    private func wine(_ id: String, name: String = "Ponto Forte", producer: String = "Ravasqueira",
                      vintage: Int?) -> Wine {
        Wine(id: id, name: name, producer: producer, vintage: vintage, origin: "", grapes: ["Syrah"],
             profile: PalateMap([:]), pairings: ["Lamb"])
    }

    // MARK: CELLAR-R13a

    @Test func CELLAR_R13a_theSameKey_isTheSameWine() {
        #expect(entry().isSameWine(as: wine("ravasqueira-ponto-forte-2024", vintage: 2024)))
    }

    @Test func CELLAR_R13a_theSameNameAndProducer_ignoringCaseAndAccents_isTheSameWine() {
        #expect(entry().isSameWine(as: wine("other-key", name: "PONTO FORTE", producer: "Ravasqueirá", vintage: 2024)))
    }

    @Test func CELLAR_R13a_aVintageOnOneSideOnly_isStillTheSameWine() {
        #expect(entry().isSameWine(as: wine("ravasqueira-ponto-forte", vintage: nil)))
        #expect(entry(id: "ravasqueira-ponto-forte", vintage: nil)
            .isSameWine(as: wine("ravasqueira-ponto-forte-2024", vintage: 2024)))
    }

    @Test func CELLAR_R13a_anotherVintage_orAnotherName_isAnotherWine() {
        #expect(!entry().isSameWine(as: wine("ravasqueira-ponto-forte-2022", vintage: 2022)))
        #expect(!entry().isSameWine(as: wine("ravasqueira-reserva-2024", name: "Reserva", vintage: 2024)))
    }

    // MARK: CELLAR-R13d

    @Test func CELLAR_R13d_theSameNameAndProducer_inAnotherYear_isAnotherVintage() {
        #expect(entry().isAnotherVintage(of: wine("ravasqueira-ponto-forte-2022", vintage: 2022)))
        #expect(!entry().isAnotherVintage(of: wine("ravasqueira-ponto-forte-2024", vintage: 2024)))
        #expect(!entry().isAnotherVintage(of: wine("ravasqueira-ponto-forte", vintage: nil)))
        #expect(!entry().isAnotherVintage(of: wine("ravasqueira-reserva-2022", name: "Reserva", vintage: 2022)))
    }

    // MARK: CELLAR-R26

    @Test func CELLAR_R26_theEntrysCopyComesFirst_theWineBehindFillsWhatItLacks() {
        let behind = wine("x", vintage: 2024)
        #expect(entry(grapes: ["Touriga Nacional"]).wine(over: behind).grapes == ["Touriga Nacional"])
        let filled = entry().wine(over: behind)
        #expect(filled.id == "ravasqueira-ponto-forte-2024")
        #expect(filled.grapes == ["Syrah"])
        #expect(filled.pairings == ["Lamb"])
    }
}
