import Testing
@testable import Core

struct LabelParserTests {
    private let vocabulary = LabelVocabulary(
        grapeTypes: ["Syrah": "Red", "Sauvignon Blanc": "White", "Cabernet Sauvignon": "Red", "Touriga Nacional": "Red",
                     "Alicante Bouschet": "Red", "Chardonnay": "White"],
        appellationRegions: ["Vinho Regional Alentejano": "Alentejo", "Douro": "Douro", "Champagne": "Champagne",
                             "Porto": "Douro"],
        appellationTypes: ["Vinho Regional Alentejano": "Red", "Douro": "Red", "Champagne": "Sparkling",
                           "Porto": "Fortified"],
        regionCountries: ["Alentejo": "Portugal", "Douro": "Portugal", "Champagne": "France", "Tuscany": "Italy"],
        countries: ["Portugal", "France", "Italy"])

    private func parse(_ lines: [LabelLine]) -> LabelFacts {
        LabelParser.parse(LabelText(lines), vocabulary: vocabulary, currentYear: 2026)
    }

    // MARK: CELLAR-R17 · Leitura

    @Test func CELLAR_R17_frontAndBack_fillTheFacts() {
        let facts = parse([
            LabelLine("RAVASQUEIRA", height: 0.06),
            LabelLine("Ponto Forte", height: 0.12),
            LabelLine("2024", height: 0.04),
            LabelLine("Vinho Regional Alentejano", height: 0.03),
            LabelLine("Syrah · Alicante Bouschet", side: .back),
            LabelLine("13,5% vol   750 ml", side: .back),
            LabelLine("Produzido e engarrafado por Monte da Ravasqueira, Arraiolos", side: .back)
        ])
        #expect(facts.name == "Ponto Forte")
        #expect(facts.producer == "Monte da Ravasqueira")
        #expect(facts.vintage == 2024)
        #expect(facts.alcohol == 13.5)
        #expect(facts.appellation == "Vinho Regional Alentejano")
        #expect(facts.region == "Alentejo")
        #expect(facts.country == "Portugal")
        #expect(facts.grapes == ["Alicante Bouschet", "Syrah"])
        #expect(facts.type == "Red")
        #expect(facts.titleLines == ["Ponto Forte", "RAVASQUEIRA"])
    }

    @Test func CELLAR_R17_vintage_skipsFoundingDates() {
        #expect(parse([LabelLine("Since 1887"), LabelLine("Reserva 2019")]).vintage == 2019)
        #expect(parse([LabelLine("Desde 1887")]).vintage == nil)
    }

    @Test func CELLAR_R17_vintage_ignoresFutureYearsAndVolumes() {
        #expect(parse([LabelLine("2031"), LabelLine("750 ml")]).vintage == nil)
    }

    @Test func CELLAR_R17_alcohol_withPointOrComma() {
        #expect(parse([LabelLine("Alc. 14.5% by vol.")]).alcohol == 14.5)
        #expect(parse([LabelLine("12,5 % vol")]).alcohol == 12.5)
        #expect(parse([LabelLine("ALCOOL 13%")]).alcohol == 13)
    }

    @Test func CELLAR_R17_alcohol_ignoresGrapeShares() {
        #expect(parse([LabelLine("85% Syrah, 15% Cabernet Sauvignon")]).alcohol == nil)
        #expect(parse([LabelLine("85% Syrah"), LabelLine("13%")]).alcohol == 13)
    }

    @Test(arguments: [
        ("Vinho Tinto", "Red"), ("Vin Rouge", "Red"), ("Vino Rosso", "Red"), ("Branco", "White"), ("Vin Blanc", "White"),
        ("Bianco", "White"), ("Rosé", "Rosé"), ("Rosado", "Rosé"), ("Espumante Bruto", "Sparkling"), ("Brut", "Sparkling"),
        ("Prosecco", "Sparkling"), ("Tawny Port", "Fortified"), ("Jerez Oloroso", "Fortified")
    ])
    func CELLAR_R17_type_fromItsWord(text: String, type: String) {
        #expect(parse([LabelLine(text)]).type == type)
    }

    @Test func CELLAR_R17_type_fortifiedOrSparkling_winsOverColour() {
        #expect(parse([LabelLine("Porto Tinto")]).type == "Fortified")
        #expect(parse([LabelLine("Rosé Brut")]).type == "Sparkling")
    }

    @Test func CELLAR_R17_type_douroSealAndWood_doNotMakeItFortified() {
        // The Retrato Branco: the IVDP seal and "madeira" beside the colour on the back label.
        let facts = parse([
            LabelLine("Retrato", height: 0.12), LabelLine("Douro"), LabelLine("Reserva 2025"),
            LabelLine("Branco / White / Blanc", side: .back),
            LabelLine("Estagiou 6 meses em madeira", side: .back),
            LabelLine("Instituto dos Vinhos do Douro e do Porto", side: .back),
            LabelLine("Rua das Flores 12, 4050-262 Porto, Portugal", side: .back)
        ])
        #expect(facts.type == "White")
        // Without a colour, the seal and the wood say nothing: the appellation does.
        #expect(parse([LabelLine("Douro"), LabelLine("Selo IVDP Douro e Porto"),
                       LabelLine("Estágio de 12 meses em barricas de madeira")]).type == "Red")
    }

    @Test(arguments: [
        ["Porto", "Reserve"], ["Madeira", "Medium Dry"], ["Vinho do Porto", "Branco"], ["Porto Branco", "Lágrima"],
        ["White Port", "Extra Dry"], ["10 Years Old Tawny"]
    ])
    func CELLAR_R17_type_portAndMadeira_stayFortified(lines: [String]) {
        #expect(parse(lines.map { LabelLine($0) }).type == "Fortified")
    }

    @Test func CELLAR_R17_type_grapeNameIsNotAColour() {
        // "Blanc" here is the grape's, so the type comes from the grape itself.
        #expect(parse([LabelLine("Sauvignon Blanc")]).type == "White")
        #expect(parse([LabelLine("Sauvignon Blanc")]).grapes == ["Sauvignon Blanc"])
    }

    @Test func CELLAR_R17_type_fromTheAppellation_whenNoWord() {
        #expect(parse([LabelLine("Champagne")]).type == "Sparkling")
    }

    @Test func CELLAR_R17_grapes_longestNameFirst() {
        #expect(parse([LabelLine("Cabernet Sauvignon")]).grapes == ["Cabernet Sauvignon"])
    }

    @Test func CELLAR_R17_country_asTheLabelWritesIt() {
        #expect(parse([LabelLine("Prodotto in Italia")]).country == "Italy")
    }

    @Test func CELLAR_R17_producer_fromItsMark() {
        let facts = parse([LabelLine("Crasto", height: 0.1), LabelLine("Quinta do Crasto", height: 0.04),
                           LabelLine("Douro", height: 0.03)])
        #expect(facts.producer == "Quinta do Crasto")
        #expect(facts.name == "Crasto")
    }

    @Test func CELLAR_R17_producer_afterBottledByInSeveralLanguages() {
        let nextLine = parse([
            LabelLine("engarrafado por | bottled by | mis en bouteille par", side: .back),
            LabelLine("ravasqueira vinhos, S.A. Arraiolos, Portugal", side: .back)
        ])
        #expect(nextLine.producer == "ravasqueira vinhos")

        let sameLine = parse([
            LabelLine("engarrafado por | bottled by | mis en bouteille par Ravasqueira Vinhos, S.A.", side: .back)
        ])
        #expect(sameLine.producer == "Ravasqueira Vinhos")

        let wrapped = parse([
            LabelLine("engarrafado por | bottled by | mis en", side: .back),
            LabelLine("bouteille par Ravasqueira Vinhos, S.A.", side: .back)
        ])
        #expect(wrapped.producer == "Ravasqueira Vinhos")
    }

    @Test func CELLAR_R17_titleLines_leaveOutWhatIsNotAName() {
        let facts = parse([LabelLine("DOURO", height: 0.2), LabelLine("Denominação de Origem Controlada", height: 0.1),
                           LabelLine("Touriga Nacional", height: 0.09), LabelLine("2019", height: 0.08),
                           LabelLine("Vinha Grande", height: 0.07)])
        #expect(facts.titleLines == ["Vinha Grande"])
        #expect(facts.producer == nil)
    }

    @Test func CELLAR_R21_nothingRead_isEmpty() {
        #expect(LabelText([LabelLine("  "), LabelLine("2019")]).isEmpty)
        #expect(!parse([]).hasName)
    }

    // MARK: CELLAR-R17 · Temperatura de servir

    @Test func CELLAR_R17_servingTemperature_inTheWaysLabelsWriteIt() {
        #expect(LabelParser.serving(in: [LabelLine("Serve at 16-18°C", side: .back)]) == 16...18)
        #expect(LabelParser.serving(in: [LabelLine("Servir a 16 – 18 ºC", side: .back)]) == 16...18)
        #expect(LabelParser.serving(in: [LabelLine("Servire a 14° / 16°C", side: .back)]) == 14...16)
        #expect(LabelParser.serving(in: [LabelLine("Temperatura de serviço 8 a 10 ºC", side: .back)]) == 8...10)
        #expect(LabelParser.serving(in: [LabelLine("Serve chilled at 8 °C", side: .back)]) == 8...8)
    }

    @Test func CELLAR_R17_noServingTemperature_whenThereIsNone() {
        #expect(LabelParser.serving(in: [LabelLine("13,5% vol   750 ml"), LabelLine("2019")]) == nil)
        // Too warm to be a serving temperature.
        #expect(LabelParser.serving(in: [LabelLine("Fermented at 28-30°C")]) == nil)
    }

    @Test func CELLAR_R17_theParser_readsTheServingTemperature() {
        let facts = parse([LabelLine("Ponto Forte", height: 0.12), LabelLine("Serve at 16-18°C", side: .back)])
        #expect(facts.serving == 16...18)
    }

    // MARK: CELLAR-R30 · Certificação

    @Test func CELLAR_R30_theColossal_readsItsRegionalWineAndItsGrandeReserva() {
        let facts = parse([
            LabelLine("COLOSSAL", height: 0.12),
            LabelLine("GRANDE RESERVA", height: 0.05),
            LabelLine("CASA SANTOS LIMA", height: 0.04),
            LabelLine("VINHO REGIONAL LISBOA", side: .back),
            LabelLine("2023", side: .back)
        ])
        #expect(facts.name == "COLOSSAL")
        #expect(facts.designation == "Grande Reserva")
        #expect(facts.appellation == "VINHO REGIONAL LISBOA")
        #expect(facts.titleLines.contains("GRANDE RESERVA") == false)
    }

    @Test func CELLAR_R30_appellationKnown_getsTheCategoryWrittenInFull() {
        let facts = parse([LabelLine("Quinta Nova", height: 0.1),
                           LabelLine("DOURO", side: .back),
                           LabelLine("Denominação de Origem Controlada", side: .back)])
        #expect(facts.appellation == "Douro DOC")
        #expect(facts.region == "Douro")
    }

    @Test func CELLAR_R30_appellationThatSaysItsCategory_staysAsItIs() {
        let facts = parse([LabelLine("Ponto Forte", height: 0.1), LabelLine("Vinho Regional Alentejano")])
        #expect(facts.appellation == "Vinho Regional Alentejano")
    }

    @Test func CELLAR_R30_medalsAndScores_withTheirCompetitionNearby() {
        let facts = parse([
            LabelLine("Ponto Forte", height: 0.1),
            LabelLine("MÉDAILLE D'OR", height: 0.01),
            LabelLine("CONCOURS MONDIAL DE BRUXELLES", height: 0.01),
            LabelLine("2022", height: 0.01),
            LabelLine("92 points · James Suckling", side: .back)
        ])
        #expect(facts.awards == [
            WineAward(competition: "Concours Mondial de Bruxelles", medal: .gold, year: 2022),
            WineAward(competition: "James Suckling", points: 92)
        ])
    }

    @Test func CELLAR_R30_aMedalWordAlone_orAReservado_isNothing() {
        let facts = parse([LabelLine("Casillero", height: 0.1), LabelLine("Reservado", height: 0.05),
                           LabelLine("A golden colour and gold reflections", side: .back)])
        #expect(facts.awards.isEmpty)
        #expect(facts.designation == nil)
    }

    // MARK: CELLAR-R23 · Madeira

    @Test func CELLAR_R23_monthsInWood_andTheWoods_areRead() {
        let facts = parse([
            LabelLine("Vinha Imaginária", height: 0.1),
            LabelLine("Estagiou 18 meses em barricas de carvalho francês e americano.", side: .back)
        ])
        #expect(facts.oakAging == .twelveToTwentyFour)
        #expect(facts.oakWoods == ["French oak"])
        #expect(parse([LabelLine("Aged 6 months in American oak barrels", side: .back)]).oakAging == .upToSix)
        #expect(parse([LabelLine("Élevé 2 ans en fûts de chêne", side: .back)]).oakAging == .twelveToTwentyFour)
        #expect(parse([LabelLine("Fermentado em inox, sem madeira", side: .back)]).oakAging == OakAging.none)
    }

    @Test func CELLAR_R23_monthsWithoutWood_areNotTimeInOak() {
        // "Consumir em 12 meses", a bottle's age or a guarantee are not time in wood.
        #expect(parse([LabelLine("Consumir até 12 meses após aberto", side: .back)]).oakAging == nil)
        #expect(parse([LabelLine("12 meses em garrafa", side: .back)]).oakAging == nil)
    }

    @Test func CELLAR_R23_months_makeTheRanges() {
        #expect(OakAging(months: 0) == OakAging.none)
        #expect(OakAging(months: 6) == .upToSix)
        #expect(OakAging(months: 7) == .sixToTwelve)
        #expect(OakAging(months: 12) == .sixToTwelve)
        #expect(OakAging(months: 24) == .twelveToTwentyFour)
        #expect(OakAging(months: 36) == .overTwentyFour)
    }
}
