import Foundation
import Testing
@testable import CoreUI

/// CELLAR-R16h: the picture is spoken of only when it holds the reading back.
struct LabelImageAdviceTests {
    private let start = Date(timeIntervalSince1970: 1_794_000_000)
    private let good = LabelImageQuality(brightness: 3, exposureOffset: 0, sharpness: 0.5)
    private let dark = LabelImageQuality(brightness: -4, exposureOffset: 0, sharpness: 0.5)
    private let blurred = LabelImageQuality(brightness: 3, exposureOffset: 0, sharpness: 0.01)

    private func run(_ quality: LabelImageQuality, from: Double = 0, to: Double, words: (Double) -> Int = { _ in 0 },
                     canBeShaky: Bool = true, _ advice: inout LabelImageAdvice) {
        for tick in stride(from: from, through: to, by: 0.1) {
            advice.update(quality, words: words(tick), canBeShaky: canBeShaky, at: start.addingTimeInterval(tick))
        }
    }

    @Test func CELLAR_R16h_aDarkPicture_withNothingRead_isSaidAfterAWhile() {
        var advice = LabelImageAdvice(at: start)
        run(dark, to: 2.5, &advice)
        #expect(advice.kind == nil)
        run(dark, from: 2.6, to: 3.2, &advice)
        #expect(advice.kind == .dark)
        // Something read: it goes at once.
        run(dark, from: 3.3, to: 3.3, words: { _ in 2 }, &advice)
        #expect(advice.kind == nil)
    }

    @Test func CELLAR_R16h_aDarkPicture_thatStillReads_saysNothing() {
        var advice = LabelImageAdvice(at: start)
        run(dark, to: 8, words: { Int($0) }, &advice)
        #expect(advice.kind == nil)
    }

    @Test func CELLAR_R16h_aBlurredPicture_isSaid_onlyWithTextInView() {
        var advice = LabelImageAdvice(at: start)
        run(blurred, to: 5, canBeShaky: false, &advice)
        #expect(advice.kind == nil)
        run(blurred, from: 5.1, to: 8.5, &advice)
        #expect(advice.kind == .shaky)
        // Good again for a moment: it goes.
        run(good, from: 8.6, to: 9.8, &advice)
        #expect(advice.kind == nil)
    }

    @Test func CELLAR_R16h_sharpness_tellsCrispFromFlat() {
        let size = 400
        let crisp = (0..<size * size).map { UInt8(($0 % size) / 6 % 2 == 0 ? 30 : 200) }
        let flat = [UInt8](repeating: 120, count: size * size)
        let measure = { (luma: [UInt8]) in
            LabelImageQuality.sharpness(luma: luma, width: size, height: size, bytesPerRow: size) ?? -1
        }
        #expect(measure(crisp) > LabelImageQuality.blurredSharpness)
        #expect(measure(flat) < LabelImageQuality.blurredSharpness)
    }
}
