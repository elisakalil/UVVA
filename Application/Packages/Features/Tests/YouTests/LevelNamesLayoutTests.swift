import Foundation
import Testing
@testable import You

/// The level names under the "Your level" bar never touch, in any language.
struct LevelNamesLayoutTests {
    @Test func roomyNames_stayCentredUnderTheirDots_firstAndLastFlush() {
        let xs = UnderDotsLayout.positions(widths: [40, 40, 40, 40], in: 300, minGap: 14)
        #expect(xs == [0, 80, 180, 260])
    }

    @Test func longNames_moveOffTheirDotsJustEnoughToKeepTheGap() {
        // pt-BR at 335 pt: "AVANÇADO" centred at 223 would end 5 pt before "ESPECIALISTA".
        let widths: [CGFloat] = [60, 87, 60, 77]
        let width: CGFloat = 335
        let xs = UnderDotsLayout.positions(widths: widths, in: width, minGap: 14)
        #expect(xs[0] == 0)
        #expect(xs[3] == width - widths[3])
        for index in xs.indices.dropFirst() {
            #expect(xs[index] - (xs[index - 1] + widths[index - 1]) >= 14)
        }
        #expect(xs[2] == xs[3] - 14 - widths[2])
    }
}
