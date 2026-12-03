import Foundation
import Testing
@testable import CoreUI

/// When the scan of the back label stops on its own (CELLAR-R17).
struct LabelScanSettlingTests {
    private let start = Date(timeIntervalSince1970: 1_794_000_000)

    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    /// Frames every 0.2 s up to `until`, the words growing up to `wordsUntil` and still after.
    private func scan(until: Double, wordsUntil: Double, lines: Int = 12) -> LabelScanSettling {
        var settling = LabelScanSettling(at: start)
        var time = 0.2, frame = 1
        while time <= until + 0.0001 {
            let words = Int((min(time, wordsUntil) * 10).rounded())
            settling.update(lines: lines, words: words, frames: frame, at: at(time))
            time += 0.2
            frame += 1
        }
        return settling
    }

    @Test func CELLAR_R17_aLabelThatSaidEnough_finishesHalfASecondAfterTheLastNewWord() {
        let settling = scan(until: 3.0, wordsUntil: 2.4)
        #expect(settling.state(at: at(2.8), isCovered: true) == .scanning)
        #expect(settling.state(at: at(2.95), isCovered: true) == .finished)
    }

    @Test func CELLAR_R17_otherwise_itIsOfferedAsDone_thenFinishes() {
        let settling = scan(until: 4.0, wordsUntil: 2.4)
        #expect(settling.state(at: at(3.3), isCovered: false) == .scanning)
        #expect(settling.state(at: at(3.5), isCovered: false) == .settled)
        #expect(settling.state(at: at(3.95), isCovered: false) == .finished)
    }

    @Test func CELLAR_R17_aQuietMomentBetweenTwoFrames_isNotAPause() {
        // The camera read one frame since the last new word, however long ago.
        var settling = LabelScanSettling(at: start)
        settling.update(lines: 12, words: 30, frames: 5, at: at(1))
        settling.update(lines: 12, words: 30, frames: 6, at: at(1.8))
        #expect(settling.state(at: at(3), isCovered: true) == .scanning)
        settling.update(lines: 12, words: 30, frames: 7, at: at(3.1))
        #expect(settling.state(at: at(3.1), isCovered: true) == .finished)
    }

    @Test func CELLAR_R17_aNewWord_startsTheQuietOver() {
        var settling = scan(until: 3.6, wordsUntil: 2.4)
        #expect(settling.state(at: at(3.6), isCovered: false) == .settled)
        settling.update(lines: 12, words: 99, frames: 40, at: at(3.7))
        #expect(settling.state(at: at(3.8), isCovered: false) == .scanning)
    }

    @Test func CELLAR_R17_fewLines_areNotOfferedAsDone_andEveryScanEndsBy8Seconds() {
        let settling = scan(until: 7.8, wordsUntil: 1, lines: 3)
        #expect(settling.state(at: at(7.9), isCovered: false) == .scanning)
        #expect(settling.state(at: at(8), isCovered: false) == .finished)
    }
}
