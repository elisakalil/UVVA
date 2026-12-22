import Foundation
import Testing
@testable import Core

/// CELLAR-R17c: who made the wine.
struct ProducerFinderTests {
    private static let wines: [Wine] = [
        wine("Anselmo Mendes", "Muros Antigos Alvarinho"), wine("Niepoort", "Redoma Tinto"),
        wine("Niepoort", "Vertente"), wine("Herdade das Mouras", "Conde de Arraiolos Premium")
    ]
    /// Two hundred producers and names made up, for the style to be learned from: people and houses against images.
    private static let many: [Wine] = wines + (0..<240).map { index in
        let first = ["Antonio", "Manuel", "Joao", "Pedro", "Quinta do", "Casa de"][index % 6]
        let last = ["Almeida", "Fernandes", "Rodrigues", "Marques", "Soares"][index % 5]
        return wine("\(first) \(last) \(["Neto", "Junior", "Costa", "Lopes"][index % 4]) \(Self.letters(index))",
                    "\(["Vento", "Pedra", "Lua", "Raposa"][index % 4]) \(["Azul", "Alta", "Solta"][index % 3])")
    }

    private static func letters(_ index: Int) -> String {
        String(UnicodeScalar(UInt8(97 + index % 26))) + String(UnicodeScalar(UInt8(97 + index / 26)))
    }

    private static func wine(_ producer: String, _ name: String) -> Wine {
        Wine(id: WineKey.make(producer: producer, name: name, vintage: nil), name: name, producer: producer,
             vintage: nil, type: "White", origin: "Portugal", region: "Vinho Verde", country: "Portugal",
             grapes: ["Alvarinho"], alcohol: nil, classification: "", profile: PalateMap([:]))
    }

    private func read(_ lines: [LabelLine], from wines: [Wine] = wines) -> LabelFacts {
        let vocabulary = LabelVocabulary(wines: wines)
        let finder = ProducerFinder(wines: wines, vocabulary: vocabulary, names: CatalogWineNames(wines: wines))
        return LabelParser.parse(LabelTextCleaner.clean(LabelText(lines)), vocabulary: vocabulary, currentYear: 2026,
                                 producers: finder, raw: lines)
    }

    private let passaros = [
        LabelLine("ANSELMO", height: 0.032, top: 0.14, left: 0.33, width: 0.28),
        LabelLine("MENDES", height: 0.036, top: 0.17, left: 0.35, width: 0.24),
        LabelLine("Pássaros", height: 0.229, top: 0.47, left: 0.05, width: 0.85),
        LabelLine("RESERVA", height: 0.05, top: 0.71, left: 0.32, width: 0.3),
        LabelLine("ALVARINHO", height: 0.055, top: 0.77, left: 0.22, width: 0.5)
    ]

    @Test func CELLAR_R17c_aCatalogProducer_overTwoLines_isFound() {
        let facts = read(passaros)
        #expect(facts.producer == "Anselmo Mendes")
        #expect(facts.producerProof == .catalog)
        #expect(facts.name == "Pássaros")
    }

    @Test func CELLAR_R17c_aCatalogProducer_aLetterOff_isFound() {
        var lines = passaros
        lines[1].text = "MENOES"
        #expect(read(lines).producer == "Anselmo Mendes")
    }

    @Test func CELLAR_R17c_aOneWordProducer_needsOneOfItsWines_orToBeSaidAgain() {
        let front = [LabelLine("Redoma", height: 0.12), LabelLine("NIEPOORT", height: 0.04)]
        #expect(read(front).producer == "Niepoort")
        #expect(read(front).name == "Redoma")
        let other = [LabelLine("Lagarto", height: 0.12), LabelLine("NIEPOORT", height: 0.04)]
        #expect(read(other).producerProof != .catalog)
        #expect(read(other + [LabelLine("A Niepoort nasceu em 1842", side: .back)]).producer == "Niepoort")
    }

    @Test func CELLAR_R17c_bottledBy_comesFirst_withoutTheLegalForm() {
        let facts = read(passaros + [LabelLine("Engarrafado por Adega Nova Lda", side: .back)])
        #expect(facts.producer == "Adega Nova")
        #expect(facts.producerProof == .bottledBy)
        let known = read(passaros + [LabelLine("Engarrafado por Anselmo Mendes Vinhos, Lda", side: .back)])
        #expect(known.producer == "Anselmo Mendes")
        // A code is no one.
        #expect(read(passaros + [LabelLine("Engarrafado por EX-81354", side: .back)]).producerProof == .catalog)
    }

    @Test func CELLAR_R17c_theSite_namesTheProducer() {
        let front = [LabelLine("Lagarto", height: 0.12), LabelLine("Vale Escuro", height: 0.03)]
        let known = read(front + [LabelLine("www.anselmo-mendes.pt", side: .back)])
        #expect(known.producer == "Anselmo Mendes")
        #expect(known.producerProof == .site)
        let unknown = read(front + [LabelLine("geral@valeescuro.pt", side: .back)])
        #expect(unknown.producer == "Vale Escuro")
        #expect(unknown.name == "Lagarto")
    }

    @Test func CELLAR_R17c_theCompany_onTheBack_isTheProducer() {
        let facts = read([LabelLine("Lagarto", height: 0.12), LabelLine("Vinhos do Vale Escuro, Lda", side: .back)])
        #expect(facts.producer == "Vinhos do Vale Escuro")
        #expect(facts.producerProof == .company)
    }

    @Test func CELLAR_R17c_aBrandOfOneProducer_bringsIt() {
        let facts = read([LabelLine("CONDE DE", height: 0.08, top: 0.3, left: 0.25, width: 0.5),
                          LabelLine("ARRAIOLOS", height: 0.09, top: 0.39, left: 0.2, width: 0.6)])
        #expect(facts.producer == "Herdade das Mouras")
        #expect(facts.producerProof == .brand)
        #expect(facts.producerProof?.isGuess == true)
    }

    @Test func CELLAR_R17c_withoutAProof_theLikeliestText_isAGuess() {
        let facts = read([LabelLine("Pedra Solta", height: 0.12), LabelLine("Manuel Rodrigues Costa", height: 0.03)],
                         from: Self.many)
        #expect(facts.producer == "Manuel Rodrigues Costa")
        #expect(facts.producerProof == .likely)
        #expect(facts.name == "Pedra Solta")
    }

    @Test func CELLAR_R17c_aLabelWithOnlyItsName_hasNoProducer() {
        #expect(read([LabelLine("Pedra Solta", height: 0.12), LabelLine("Lua Azul", height: 0.03)],
                     from: Self.many).producer == nil)
        #expect(read([LabelLine("Manuel Rodrigues", height: 0.12)], from: Self.many).producer == nil)
    }
}
