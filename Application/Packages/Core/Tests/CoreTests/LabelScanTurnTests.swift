import Testing
@testable import Core

/// CELLAR-R17: a back label is new text only when its words are real and are not the front's, misread.
struct LabelScanTurnTests {
    @Test func CELLAR_R17_theFrontMisreadWhileTurning_isNoNewText() {
        var scan = LabelScan()
        scan.ignoredWords = LabelScan.words(of: [LabelLine("CONDE DE ARRAIOLOS"), LabelLine("Superior")])
        for _ in 0..<3 { scan.add([LabelLine("CONDF DE ARRAIOLCS Superlor", side: .back)]) }
        #expect(scan.confirmedWords == 0)
    }

    @Test func CELLAR_R17_onlyRealWords_countAsTheBackLabel() {
        var scan = LabelScan()
        for _ in 0..<3 {
            scan.add([LabelLine("Na boca cheio xqvt brrk", side: .back)])
        }
        let real: Set<String> = ["boca", "cheio"]
        #expect(scan.newWords(isReal: real.contains) == 2)
        #expect(scan.confirmedWords == 4)
    }
}
