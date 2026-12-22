import Testing
@testable import Core

/// CELLAR-R17: the name as the label prints it, and only the places a label says.
struct LabelTitleBlockTests {
    private let vocabulary = LabelVocabulary(
        grapeTypes: ["Syrah": "Red", "Aragonez": "Red", "Trincadeira": "Red"],
        appellationRegions: ["Alentejo": "Alentejo", "Boca": "Piedmont", "Douro": "Douro"],
        appellationTypes: ["Alentejo": "Red", "Boca": "Red", "Douro": "Red"],
        regionCountries: ["Alentejo": "Portugal", "Piedmont": "Italy", "Douro": "Portugal"],
        countries: ["Portugal", "Italy"])

    private func parse(_ lines: [LabelLine]) -> LabelFacts {
        LabelParser.parse(LabelText(lines), vocabulary: vocabulary, currentYear: 2026)
    }

    /// The Conde de Arraiolos front, as the camera reads it: the name over two lines, the quality term under it, the
    /// regional wine's line between them.
    private var condeDeArraiolos: [LabelLine] {
        [
            LabelLine("CONDE DE", height: 0.08, top: 0.30, left: 0.25, width: 0.50),
            LabelLine("ARRAIOLOS", height: 0.09, top: 0.39, left: 0.20, width: 0.60),
            LabelLine("VINHO REGIONAL ALENTEJANO", height: 0.025, top: 0.50, left: 0.26, width: 0.48),
            LabelLine("Superior", height: 0.06, top: 0.54, left: 0.35, width: 0.30),
            LabelLine("2021", height: 0.03, top: 0.70, left: 0.44, width: 0.12)
        ]
    }

    @Test func CELLAR_R17_theNameIsItsWholeTitleBlock_theQualityTermIncluded() {
        let facts = parse(condeDeArraiolos)
        #expect(facts.name == "CONDE DE ARRAIOLOS Superior")
        #expect(facts.designation == "Superior")
        #expect(facts.vintage == 2021)
    }

    @Test func CELLAR_R17_aRegionalWinesAdjective_isItsRegion() {
        let facts = parse(condeDeArraiolos)
        #expect(facts.region == "Alentejo")
        #expect(facts.country == "Portugal")
    }

    @Test func CELLAR_R17_aTastingNote_isNoPlace() {
        let facts = parse(condeDeArraiolos + [
            LabelLine("Na boca é cheio e elegante, com taninos macios.", side: .back, height: 0.02)
        ])
        #expect(facts.appellation != "Boca")
        #expect(facts.region != "Piedmont")
    }

    @Test func CELLAR_R17_theProducersLine_endsTheBlock() {
        let facts = parse([
            LabelLine("RAVASQUEIRA", height: 0.06, top: 0.20, left: 0.30, width: 0.40),
            LabelLine("Ponto Forte", height: 0.12, top: 0.28, left: 0.25, width: 0.50),
            LabelLine("Produzido e engarrafado por Monte da Ravasqueira", side: .back)
        ])
        #expect(facts.name == "Ponto Forte")
    }

    @Test func CELLAR_R17_aLineInAnotherColumn_isNotInTheName() {
        let facts = parse([
            LabelLine("Pouca Roupa", height: 0.10, top: 0.30, left: 0.10, width: 0.35),
            LabelLine("Tinto Alentejo", height: 0.06, top: 0.30, left: 0.70, width: 0.25)
        ])
        #expect(facts.name == "Pouca Roupa")
    }

    @Test func CELLAR_R17_aBrandOfOneProducer_bringsItsProducer() {
        let wine = { (name: String, producer: String) in
            Wine(id: name, name: name, producer: producer, origin: "Alentejo, Portugal", profile: PalateMap([:]))
        }
        let names = CatalogWineNames(wines: [
            wine("Conde de Arraiolos Premium", "Herdade das Mouras"),
            wine("Monte Velho Tinto", "Herdade do Esporão"),
            wine("Monte Velho Branco", "Outra Adega")
        ])
        #expect(names.producer(named: "CONDE DE ARRAIOLOS Superior") == "Herdade das Mouras")
        // Two producers share it: no producer.
        #expect(names.producer(named: "Monte Velho Reserva") == nil)
    }
}
