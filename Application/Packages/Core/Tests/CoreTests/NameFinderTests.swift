import Testing
@testable import Core

/// CELLAR-R17d: the name comes from the label, by leaving out what is something else and by the size of the type. No
/// catalog wine is needed for any of these.
struct NameFinderTests {
    private func line(_ text: String, _ height: Double, _ top: Double, left: Double = 0.25, width: Double = 0.5,
                      side: LabelSide = .front) -> LabelLine {
        LabelLine(text, side: side, height: height, top: top, left: left, width: width)
    }

    private func find(_ lines: [LabelLine], producer: String? = "Casa Nova", grapes: [String] = ["Alvarinho"],
                      places: [String] = ["Douro", "Portugal"], designation: String? = nil,
                      raw: [LabelLine]? = nil) -> NameFinding? {
        NameFinder(producer: producer, grapes: grapes, places: places, designation: designation)
            .find(front: lines.filter { $0.side == .front }, back: lines.filter { $0.side == .back }, raw: raw)
    }

    @Test func CELLAR_R17d_theName_isWhatIsLeft_inTheBiggestType() {
        let found = find([line("CASA NOVA", 0.04, 0.1), line("Vento Solto", 0.18, 0.4), line("RESERVA", 0.05, 0.65),
                          line("ALVARINHO", 0.05, 0.72), line("DOURO", 0.03, 0.85)], designation: "Reserva")
        #expect(found == NameFinding(name: "Vento Solto", proof: .own))
    }

    @Test func CELLAR_R17d_aBiggerProducer_isNotTheName() {
        let found = find([line("CASA NOVA", 0.2, 0.2), line("Vento Solto", 0.06, 0.5), line("DOURO", 0.04, 0.8)])
        #expect(found?.name == "Vento Solto")
    }

    @Test func CELLAR_R17d_aBiggerGrapeOrPlace_isNotTheName() {
        #expect(find([line("ALVARINHO", 0.2, 0.2), line("Vento Solto", 0.06, 0.6)])?.name == "Vento Solto")
        #expect(find([line("DOURO", 0.2, 0.2), line("Vento Solto", 0.06, 0.6)])?.name == "Vento Solto")
    }

    @Test func CELLAR_R17d_aGrapeOrATerm_asBigAndBesideIt_isPartOfTheName() {
        #expect(find([line("Vento Solto", 0.1, 0.3), line("Reserva", 0.08, 0.42)], designation: "Reserva")?.name
                == "Vento Solto Reserva")
        // As big, but far from it.
        #expect(find([line("Vento Solto", 0.1, 0.1), line("Reserva", 0.08, 0.7)], designation: "Reserva")?.name
                == "Vento Solto")
    }

    @Test func CELLAR_R17d_aNameOverLines_isReadWhole() {
        #expect(find([line("SENHOR DOS", 0.08, 0.3), line("VENTOS", 0.09, 0.4)])?.name == "SENHOR DOS VENTOS")
    }

    @Test func CELLAR_R17d_linesOfTheHouse_andSentences_areNoName() {
        let found = find([line("DESDE 1920", 0.09, 0.1), line("Vento Solto", 0.08, 0.4),
                          line("Um vinho feito com o tempo e a terra", 0.09, 0.7)])
        #expect(found?.name == "Vento Solto")
    }

    @Test func CELLAR_R17d_twoTextsAsLikely_areAskedAbout() {
        let found = find([line("Vento Solto", 0.1, 0.1), line("Pedra Fria", 0.1, 0.7)])
        #expect(found?.proof == .doubtful)
        #expect(find([line("Vento Solto", 0.2, 0.1), line("Pedra Fria", 0.05, 0.7)])?.proof == .own)
    }

    @Test func CELLAR_R17d_withoutANameOfItsOwn_theGrape_thePlace_thenTheProducer() {
        #expect(find([line("CASA NOVA", 0.05, 0.1), line("ALVARINHO", 0.1, 0.4), line("RESERVA", 0.03, 0.8)],
                     designation: "Reserva") == NameFinding(name: "Alvarinho Reserva", proof: .grape))
        #expect(find([line("CASA NOVA", 0.05, 0.1), line("DOURO", 0.1, 0.4)], grapes: [])
                == NameFinding(name: "Douro", proof: .place))
        #expect(find([line("CASA NOVA", 0.1, 0.1)], grapes: [], places: [])
                == NameFinding(name: "Casa Nova", proof: .producer))
        #expect(find([line("Alvarinho", 0.02, 0.1, side: .back)]) == nil)
    }

    @Test func CELLAR_R17d_aBiggerMisreadText_isWaitedFor() {
        let read = [line("CASA NOVA", 0.05, 0.1), line("ALVARINHO", 0.05, 0.6)]
        #expect(find(read, raw: read + [line("V£nt@ S0lt0", 0.2, 0.3)]) == nil)
    }

    @Test func CELLAR_R17d_anArticleOnItsOwnLine_isPartOfTheName() {
        #expect(find([line("LE", 0.06, 0.32), line("MARQUIS", 0.09, 0.4)])?.name == "LE MARQUIS")
    }

    @Test func CELLAR_R17d_whileTheProducerIsNotKnown_theBiggerTextIsAskedAbout() {
        let finder = NameFinder(likeness: { $0.hasPrefix("Casa") ? 2 : -1 })
        let front = [line("Casa Nova", 0.12, 0.1), line("Vento Solto", 0.06, 0.5)]
        #expect(finder.find(front: front, back: [])?.proof == .doubtful)
        // A little smaller only, the text that does not look like a producer is the name.
        #expect(finder.find(front: [line("Casa Nova", 0.12, 0.1), line("Vento Solto", 0.1, 0.5)], back: [])?.name
                == "Vento Solto")
    }

    @Test func CELLAR_R17d_theHousesShortName_inBigType_isTheName() {
        #expect(find([line("CRASTO", 0.1, 0.2), line("Quinta do Crasto", 0.04, 0.5), line("DOURO", 0.03, 0.8)],
                     producer: "Quinta do Crasto")?.name == "CRASTO")
    }
}
