import CoreGraphics
import Foundation
import Testing
@testable import CoreUI

/// CELLAR-R16g: one camera for every scanner. The simulator has none, so only who holds it is tested here.
@MainActor
struct SharedLabelCameraTests {
    @Test func CELLAR_R16g_theSameCamera_isKeptBetweenScanners() async {
        let shared = SharedLabelCamera()
        let (first, second) = (UUID(), UUID())
        let camera = await shared.take(first)
        shared.giveBack(first)
        #expect(!shared.isTaken)
        #expect(await shared.take(second) === camera)
        #expect(camera != nil)
    }

    @Test func CELLAR_R16g_fromOneModeToTheOther_theOneLeavingStopsNothing() async {
        let shared = SharedLabelCamera()
        let (label, list) = (UUID(), UUID())
        _ = await shared.take(label)
        shared.imageShown(label)
        #expect(shared.showing != nil)
        _ = await shared.take(list)
        shared.giveBack(label)
        #expect(shared.isTaken)
        #expect(shared.showing != nil)
        shared.giveBack(list)
        #expect(!shared.isTaken)
        #expect(shared.showing == nil)
    }

    @Test func CELLAR_R16g_aScanEndedByTheScreenLeaving_isOnlyItsOwn() {
        let scanner = LabelScanner()
        let old = scanner.begin(side: .front, label: .zero, preview: .zero) { _ in }
        let new = scanner.begin(side: .front, label: .zero, preview: .zero) { _ in }
        #expect(scanner.finish(old).seconds == nil)
        #expect(scanner.finish(new).seconds != nil)
    }

    @Test func CELLAR_R16g_withNoFrame_theWaitEnds() async {
        await LabelScanner().nextFrame(within: .milliseconds(20))
    }
}
