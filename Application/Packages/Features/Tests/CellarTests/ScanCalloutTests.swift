import CoreGraphics
import Testing
@testable import CoreUI

/// CELLAR-R16b: each value read points at the line that holds it, out to the nearer side.
struct ScanCalloutTests {
    private let lines = [
        LocatedText(text: "PÁSSAROS", point: CGPoint(x: 0.5, y: 0.2), width: 0.5),
        LocatedText(text: "Vinho Regional Alentejano", point: CGPoint(x: 0.4, y: 0.6), width: 0.6),
        LocatedText(text: "13,5% vol 750ml", point: CGPoint(x: 0.7, y: 0.8), width: 0.3)
    ]

    @Test func CELLAR_R16b_aValue_isFoundInTheLineThatHoldsIt() {
        #expect(ScanCalloutMatch.locate("Pássaros", in: lines) == CGPoint(x: 0.5, y: 0.2))
        #expect(ScanCalloutMatch.locate("Alentejo", in: lines) == CGPoint(x: 0.4, y: 0.6))
        #expect(ScanCalloutMatch.locate("13,5%", in: lines) == CGPoint(x: 0.7, y: 0.8))
        #expect(ScanCalloutMatch.locate("Alvarinho", in: lines) == nil)
    }

    @Test func CELLAR_R16f_aNameOverSeveralLines_orALetterOff_isFound() {
        let front = [LocatedText(text: "CONDE DE", point: CGPoint(x: 0.5, y: 0.2), width: 0.4),
                     LocatedText(text: "ARRAIOLQS", point: CGPoint(x: 0.5, y: 0.3), width: 0.6),
                     LocatedText(text: "Superior", point: CGPoint(x: 0.5, y: 0.5), width: 0.3)]
        #expect(ScanCalloutMatch.locate("CONDE DE ARRAIOLOS Superior", in: front) == CGPoint(x: 0.5, y: 0.3))
        #expect(ScanCalloutMatch.locate("Quinta do Vale", in: front) == nil)
    }

    @Test func CELLAR_R16b_valuesOnOneSide_areKeptApart() {
        let frame = CGRect(x: 0, y: 0, width: 300, height: 300)
        let placed = ScanCalloutLayer.place([ScanCallout(id: "A", point: CGPoint(x: 0.2, y: 0.5)),
                                             ScanCallout(id: "B", point: CGPoint(x: 0.3, y: 0.51)),
                                             ScanCallout(id: "C", point: CGPoint(x: 0.8, y: 0.5))], in: frame)
        let left = placed.filter(\.toLeft).map(\.y)
        #expect(left.count == 2)
        #expect(left[1] - left[0] >= ScanCalloutLayer.rowGap)
        #expect(placed.first { $0.id == "C" }?.toLeft == false)
    }
}
