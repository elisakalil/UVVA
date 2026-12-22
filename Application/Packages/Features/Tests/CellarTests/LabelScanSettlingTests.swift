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

    // MARK: CELLAR-R17 · As tentativas do verso

    @Test func CELLAR_R17_turned_andCovered_twoAccurateReadsWithNothingNew_finish() {
        var settling = LabelScanSettling(at: start)
        settling.update(lines: 8, words: 20, frames: 10, at: at(1.6))
        settling.update(lines: 8, words: 20, frames: 11, at: at(1.8), isFine: true)
        #expect(settling.state(at: at(1.8), isCovered: true) == .scanning)
        settling.update(lines: 8, words: 20, frames: 12, at: at(1.9), isFine: true)
        #expect(settling.state(at: at(1.9), isCovered: true) == .finished)
    }

    @Test func CELLAR_R17_turned_sixAccurateReads_spendTheBudget() {
        var settling = LabelScanSettling(at: start)
        settling.update(lines: 8, words: 20, frames: 10, at: at(1.6))
        for read in 1...6 {
            // Each brings a new word: the label still passing, and the reading not covered.
            #expect(settling.state(at: at(1.6 + Double(read) * 0.3), isCovered: false) == .scanning)
            settling.update(lines: 8, words: 20 + read, frames: 10 + read, at: at(1.6 + Double(read) * 0.35),
                            isFine: true)
        }
        #expect(settling.state(at: at(3.8), isCovered: false) == .finished)
    }

    @Test func CELLAR_R17_beforeTheTurn_accurateReadsAreNoAttempts() {
        var settling = LabelScanSettling(at: start)
        for read in 1...8 { settling.update(lines: 2, words: 3, frames: read, at: at(Double(read) * 0.3), isFine: true) }
        #expect(settling.state(at: at(3), isCovered: true) == .scanning)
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

    @Test func CELLAR_R17_fewLines_areNotOfferedAsDone_andEveryScanEnds8SecondsAfterTheTurn() {
        // Six new words, the bottle turned, at 0.6 s.
        let settling = scan(until: 8.4, wordsUntil: 1, lines: 3)
        #expect(settling.state(at: at(8.55), isCovered: false) == .scanning)
        #expect(settling.state(at: at(8.65), isCovered: false) == .finished)
    }

    @Test func CELLAR_R17_aBottleNotTurned_isWaitedFor_notCutAt8Seconds() {
        // A few words are no turned bottle: the scan waits up to 20 s.
        var settling = LabelScanSettling(at: start)
        for frame in 1...50 { settling.update(lines: 4, words: 3, frames: frame, at: at(Double(frame) * 0.2)) }
        #expect(settling.state(at: at(10), isCovered: false) == .scanning)
        #expect(settling.state(at: at(19.9), isCovered: false) == .scanning)
        #expect(settling.state(at: at(20), isCovered: false) == .finished)
    }

    @Test func CELLAR_R17_theFrontStillInView_bringsNoNewWord_andTheScanWaitsForTheTurn() {
        // The front's words are left out: covered or not, no word means the bottle has not turned.
        var settling = LabelScanSettling(at: start)
        for frame in 1...20 { settling.update(lines: 7, words: 0, frames: frame, at: at(Double(frame) * 0.2)) }
        #expect(settling.state(at: at(4), isCovered: true) == .scanning)
        #expect(settling.state(at: at(19.9), isCovered: true) == .scanning)
        #expect(settling.state(at: at(20), isCovered: true) == .finished)
    }

    @Test func CELLAR_R17_aFewWords_orAMomentTooShort_doNotEndTheScan() {
        var settling = LabelScanSettling(at: start)
        settling.update(lines: 7, words: 3, frames: 1, at: at(0.2))
        settling.update(lines: 7, words: 3, frames: 5, at: at(1))
        #expect(settling.state(at: at(2), isCovered: true) == .scanning)
        var quick = LabelScanSettling(at: start)
        quick.update(lines: 8, words: 20, frames: 1, at: at(0.1))
        quick.update(lines: 8, words: 20, frames: 4, at: at(0.7))
        #expect(quick.state(at: at(1.2), isCovered: true) == .scanning)
        #expect(quick.state(at: at(1.5), isCovered: true) == .finished)
    }
}
