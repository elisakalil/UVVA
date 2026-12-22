import Testing
@testable import Core

/// CELLAR-R17: only real words reach the note.
struct LabelLexiconTests {
    private let lexicon = LabelLexicon(
        words: ["conde", "arraiolos", "herdade", "mouras", "alentejo", "superior", "vinho", "regional", "alentejano",
                "syrah", "aragonez", "pajaros", "pisano"],
        fixed: ["alentejo", "superior", "vinho", "regional", "alentejano", "syrah", "aragonez"],
        dictionary: { ["na", "boca", "cheio", "elegante", "com", "taninos", "macios", "garrafa"].contains($0) },
        accented: { ["passaros": "pássaros"][$0] })

    @Test func CELLAR_R17_aMisreadWord_onTheBack_isPutRightToTheCatalogs() {
        let (lines, changes) = lexicon.filter([LabelLine("CONDE DE ARRAIOLQS", side: .back, height: 0.02)])
        #expect(lines.map(\.text) == ["CONDE DE ARRAIOLOS"])
        #expect(changes.map(\.text) == ["ARRAIOLQS → ARRAIOLOS"])
    }

    @Test func CELLAR_R17d_theFront_isPutRightOnlyToGrapesPlacesAndTerms() {
        let (lines, _) = lexicon.filter([LabelLine("Vento Solto", height: 0.2), LabelLine("ALENTEJQ", height: 0.03),
                                         LabelLine("PISANA", height: 0.03)])
        // Pisana may be a house of its own: it is not made the catalog's Pisano.
        #expect(lines.map(\.text) == ["Vento Solto", "ALENTEJO", "PISANA"])
    }

    @Test func CELLAR_R17_aTitle_getsItsAccentsBack_andIsNeverAnotherWinesWord() {
        // The Pássaros of Anselmo Mendes, its accent lost: once "Pajaros", from another producer's wine.
        let (lines, changes) = lexicon.filter([LabelLine("Passaros", height: 0.22), LabelLine("ANSELMO", height: 0.03)])
        #expect(lines.first?.text == "Pássaros")
        #expect(changes.first?.text == "Passaros → Pássaros")
        // Without the dictionary's word, it stays as read.
        #expect(lexicon.filter([LabelLine("Pasaros", height: 0.22)]).lines.map(\.text) == ["Pasaros"])
        // Nor with that wine's producer beside it: the label's name is the label's.
        #expect(lexicon.filter([LabelLine("Pasaros", height: 0.22), LabelLine("Pisano", height: 0.03)]).lines.first?.text
                == "Pasaros")
    }

    @Test func CELLAR_R17_aLineOfNoise_isDropped() {
        let (lines, changes) = lexicon.filter([
            LabelLine("CONDE DE ARRAIOLOS", height: 0.08),
            LabelLine("xqv trrn bkz", side: .back, height: 0.02),
            LabelLine("Na boca cheio e elegante", side: .back, height: 0.02)
        ])
        #expect(lines.map(\.text) == ["CONDE DE ARRAIOLOS", "Na boca cheio e elegante"])
        #expect(changes.map(\.text) == ["✕ xqv trrn bkz"])
    }

    @Test func CELLAR_R17_aCharacterNoLabelPrints_dropsTheLine() {
        let (lines, _) = lexicon.filter([LabelLine("¥ garrafa", side: .back)])
        #expect(lines.isEmpty)
    }

    @Test func CELLAR_R17_aFancifulName_staysWhenReadAlikeTwice_orWhenItIsTheTitle() {
        let steady = LabelLine("Xisto Ilimitado", side: .back, height: 0.02, reads: 2)
        #expect(lexicon.filter([steady]).lines.map(\.text) == ["Xisto Ilimitado"])
        let title = [LabelLine("Xisto Ilimitado", height: 0.10), LabelLine("vinho regional", height: 0.03)]
        #expect(lexicon.filter(title).lines.count == 2)
        let once = LabelLine("Xisto Ilimitado", side: .back, height: 0.02)
        #expect(lexicon.filter([once]).lines.isEmpty)
    }

    @Test func CELLAR_R17_ofTheRecognizersCandidates_theOneWithRealWordsWins() {
        var line = LabelLine("Herdadc das Mourns", side: .back, height: 0.02)
        line.alternatives = ["Herdade das Mouras"]
        #expect(lexicon.filter([line]).lines.map(\.text) == ["Herdade das Mouras"])
    }

    @Test func CELLAR_R17_figuresAreRealWords() {
        #expect(lexicon.isReal("13,5%"))
        #expect(lexicon.isReal("750ml"))
        #expect(lexicon.isReal("2021"))
    }
}
