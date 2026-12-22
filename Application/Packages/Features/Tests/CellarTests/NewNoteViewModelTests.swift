import Core
import Foundation
import Testing
@testable import CoreUI

@MainActor
final class PrepareCameraStub: PrepareCameraUseCaseProtocol {
    var access: CameraAccess
    init(_ access: CameraAccess) { self.access = access }
    func execute() async -> CameraAccess { access }
}

@MainActor
final class ReadLabelStub: ReadLabelUseCaseProtocol {
    var result: LabelReadResult
    /// The front's lines, read as soon as it is taken.
    var front: [LabelLine]? = [LabelLine("Ponto Forte", height: 0.12)]
    /// The back label's lines from which the label has said enough.
    var coveredFrom = Int.max
    var dishes: [String] = []
    private(set) var reads: [(Data, Data)] = []
    private(set) var frontReads: [Data] = []
    private(set) var frontLines: [[LabelLine]?] = []
    private(set) var scans: [LabelScan?] = []
    private(set) var checked: [(front: [LabelLine], back: [LabelLine])] = []
    private(set) var suggested: [Wine] = []
    init(_ result: LabelReadResult) { self.result = result }
    func readFront(_ photo: Data) async -> [LabelLine]? {
        frontReads.append(photo)
        return front
    }
    func covers(front: [LabelLine], back: [LabelLine]) async -> Bool {
        checked.append((front, back))
        return back.count >= coveredFrom
    }
    func execute(front: Data, frontLines: [LabelLine]?, back: Data, backScan: LabelScan?,
                 onStage: @MainActor (LabelReadStage) -> Void) async -> LabelReadResult {
        reads.append((front, back))
        self.frontLines.append(frontLines)
        scans.append(backScan)
        return result
    }
    func suggestPairings(for wine: Wine) async -> [String] {
        suggested.append(wine)
        return dishes
    }
    /// CELLAR-R16e: whether the front's lines are a wine label's.
    var looksLikeLabel = true
    func isLabel(_ lines: [LabelLine]) async -> Bool { looksLikeLabel }

    /// What the recording's lines say (CELLAR-R16b): the name once a line holds "Ponto Forte", the alcohol once one
    /// holds "% vol".
    /// What the front says beyond its name, for every read (CELLAR-R17's attempts).
    var facts: LabelFacts?
    func identify(_ lines: [LabelLine]) async -> LabelFacts? {
        var facts = self.facts ?? LabelFacts()
        if lines.contains(where: { $0.text == "Ponto Forte" }) { facts.name = "Ponto Forte" }
        if lines.contains(where: { $0.text.contains("% vol") }) { facts.alcohol = 14 }
        if lines.contains(where: { $0.text == "Syrah" }) { facts.grapes = ["Syrah"] }
        return facts
    }
}

@MainActor
final class ReadManualStub: ReadManualUseCaseProtocol {
    var wine: Wine?
    var error: Error?
    private(set) var facts: [LabelFacts] = []
    init(_ wine: Wine?) { self.wine = wine }
    func execute(_ facts: LabelFacts) async throws -> Wine {
        self.facts.append(facts)
        if let error { throw error }
        guard let wine else { throw ReaderStub.Failure.offline }
        return wine
    }
}

@MainActor
final class SaveNewNoteSpy: SaveNewNoteUseCaseProtocol {
    var error: Error?
    private(set) var saved: [NewNoteDraft] = []
    func execute(_ draft: NewNoteDraft) async throws {
        if let error { throw error }
        saved.append(draft)
    }
}

@MainActor
struct NewNoteViewModelTests {
    let read = ReadLabelStub(.read(Labels.pontoForte))
    let manual = ReadManualStub(Labels.pontoForte)
    let save = SaveNewNoteSpy()
    let events = Events()

    @MainActor final class Events {
        var saved = 0
    }

    private func make(_ access: CameraAccess = .authorized) -> NewNoteViewModel {
        NewNoteViewModel(prepareCamera: PrepareCameraStub(access), readLabel: read, readManual: manual,
                         saveNewNote: save, frontConfirmation: .zero, frontAttempts: 0, frontShowing: .zero,
                         onSaved: { [events] _ in events.saved += 1 })
    }

    // MARK: CELLAR-R14a

    @Test func CELLAR_R14a_aWineFromTheHome_skipsTheCamera_andSavesWithItsVerdict() async {
        let viewModel = NewNoteViewModel(wine: Labels.pontoForte,
                                         prepareCamera: PrepareCameraStub(.denied), readLabel: read, readManual: manual,
                                         saveNewNote: save, onSaved: { [events] _ in events.saved += 1 })
        await viewModel.start()
        #expect(viewModel.uiModel.step == .note)
        #expect(viewModel.uiModel.title == Labels.pontoForte.name)
        #expect(viewModel.uiModel.tasting == .asking)
        #expect(!viewModel.uiModel.isRatedBefore)
        viewModel.answer(hasTasted: true)
        viewModel.pick(.yes)
        #expect(viewModel.uiModel.canSave)
        await viewModel.save()
        #expect(save.saved.map(\.verdict) == [.yes])
        #expect(events.saved == 1)
    }

    @Test func CELLAR_R14a_aWineRatedBefore_asksToRateItAgain_andNoKeepsItsVerdict() async {
        let viewModel = NewNoteViewModel(wine: Labels.pontoForte, ratedVerdict: .maybe,
                                         prepareCamera: PrepareCameraStub(.denied), readLabel: read, readManual: manual,
                                         saveNewNote: save, onSaved: { [events] _ in events.saved += 1 })
        await viewModel.start()
        #expect(viewModel.uiModel.isRatedBefore)
        viewModel.answer(hasTasted: false)
        #expect(viewModel.uiModel.tasting == .keptRating)
        await viewModel.save()
        #expect(save.saved.map(\.verdict) == [.maybe])
        #expect(save.saved.map(\.status) == [.tasted])
    }

    // MARK: CELLAR-R15 / R22

    @Test func CELLAR_R15_start_opensTheFrontPhoto() async {
        let viewModel = make()
        await viewModel.start()
        #expect(viewModel.uiModel.step == .front)
        #expect(viewModel.uiModel.captureTitle == viewModel.uiModel.resources.frontTitleText)
        #expect(viewModel.uiModel.captureSteps.map(\.isCurrent) == [true, false])
    }

    @Test func CELLAR_R22_cameraOff_showsTheMessage() async {
        let viewModel = make(.denied)
        await viewModel.start()
        #expect(viewModel.uiModel.step == .cameraDenied)
    }

    // MARK: CELLAR-R16 / R17

    @Test func CELLAR_R17_bothPhotos_areRead_andTheWineShows() async {
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        #expect(viewModel.uiModel.step == .back)
        #expect(viewModel.uiModel.captureSteps.map(\.isDone) == [true, false])
        await viewModel.capture(Data([2]))
        #expect(read.reads.map(\.0) == [Data([1])])
        #expect(read.reads.map(\.1) == [Data([2])])
        #expect(viewModel.uiModel.step == .note)
        #expect(viewModel.uiModel.title == "Ponto Forte")
        #expect(viewModel.uiModel.wine?.producer == "Ravasqueira")
        #expect(viewModel.uiModel.facts.map(\.label) == ["Style", "Vintage"])
        #expect(viewModel.uiModel.wine?.grapes.contains("Syrah") == true)
        #expect(viewModel.uiModel.wine?.profile.values.count == PalateAxis.allCases.count)
        #expect(viewModel.uiModel.findURL != nil)
    }

    @Test func CELLAR_R17_theFront_isReadWhileTheBackIsScanned_andNotReadAgain() async {
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]), reading: Data([9]))
        #expect(viewModel.uiModel.step == .back)
        await viewModel.capture(Data([2]))
        // The full-size copy, read once, as soon as it was taken.
        #expect(read.frontReads == [Data([9])])
        #expect(read.frontLines.map { $0?.map(\.text) } == [["Ponto Forte"]])
    }

    @Test func CELLAR_R17_theScan_canStopOnceTheLabelHasSaidEnough_andANewScanStartsOver() async {
        read.coveredFrom = 2
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        viewModel.scanned([])
        viewModel.scanned([LabelLine("Syrah", side: .back)])
        await settle()
        #expect(!viewModel.uiModel.isScanCovered)
        viewModel.scanned([LabelLine("Syrah", side: .back), LabelLine("14% vol", side: .back)])
        await settle()
        #expect(viewModel.uiModel.isScanCovered)
        // Checked with the front as it was read.
        #expect(read.checked.last?.front.map(\.text) == ["Ponto Forte"])
        viewModel.scanned([])
        #expect(!viewModel.uiModel.isScanCovered)
    }

    @Test func CELLAR_R16b_theFrontIsFound_onceItsLinesNameTheWine_andTheChipsShowWhatWasRead() async {
        let viewModel = make()
        await viewModel.start()
        viewModel.scannedFront([])
        viewModel.scannedFront([LabelLine("Tejo")])
        await settle()
        #expect(!viewModel.uiModel.isFrontFound)
        viewModel.scannedFront([LabelLine("Tejo"), LabelLine("Ponto Forte")])
        await settle()
        #expect(viewModel.uiModel.isFrontFound)
        #expect(viewModel.uiModel.liveChips == ["Ponto Forte"])
        // A new recording starts over.
        viewModel.scannedFront([])
        #expect(!viewModel.uiModel.isFrontFound)
        #expect(viewModel.uiModel.liveChips.isEmpty)
    }

    @Test func CELLAR_R16b_aNameNotKnown_isFound_onlyOnceItHolds() async {
        let viewModel = NewNoteViewModel(prepareCamera: PrepareCameraStub(.authorized), readLabel: read,
                                         readManual: manual, saveNewNote: save,
                                         frontConfirmation: .milliseconds(150), frontAttempts: 0,
                                         frontShowing: .zero, onSaved: { _ in })
        await viewModel.start()
        viewModel.scannedFront([LabelLine("Ponto Forte")])
        await settle()
        #expect(!viewModel.uiModel.isFrontFound)
        // The same lines, nothing new: looked at again once the name has held.
        try? await Task.sleep(for: .milliseconds(400))
        await settle()
        #expect(viewModel.uiModel.isFrontFound)
    }

    // MARK: CELLAR-R17 · As tentativas da frente

    @Test func CELLAR_R17_onceTheNameHolds_theFrontIsReadAgain_untilTwoReadsSayNothingNew() async {
        let viewModel = NewNoteViewModel(prepareCamera: PrepareCameraStub(.authorized), readLabel: read,
                                         readManual: manual, saveNewNote: save, frontConfirmation: .zero,
                                         frontAttempts: 4, frontShowing: .zero, onSaved: { _ in })
        await viewModel.start()
        viewModel.scannedFront([LabelLine("Ponto Forte")])
        await settle()
        #expect(!viewModel.uiModel.isFrontFound)
        viewModel.frontAttempted()
        #expect(!viewModel.uiModel.isFrontFound)
        viewModel.frontAttempted()
        #expect(viewModel.uiModel.isFrontFound)
    }

    @Test func CELLAR_R17_aFrontThatSaysItAll_isFoundAtOnce() async {
        read.facts = LabelFacts(name: "Ponto Forte", producer: "Ravasqueira", vintage: 2022, region: "Alentejo")
        let viewModel = NewNoteViewModel(prepareCamera: PrepareCameraStub(.authorized), readLabel: read,
                                         readManual: manual, saveNewNote: save, frontConfirmation: .zero,
                                         frontAttempts: 4, frontShowing: .zero, onSaved: { _ in })
        await viewModel.start()
        viewModel.scannedFront([LabelLine("Ponto Forte")])
        await settle()
        #expect(viewModel.uiModel.isFrontFound)
    }

    @Test func CELLAR_R16f_theFrontsTexts_showBeforeItIsFound_forLongEnoughToBeSeen() async {
        let viewModel = NewNoteViewModel(prepareCamera: PrepareCameraStub(.authorized), readLabel: read,
                                         readManual: manual, saveNewNote: save, frontConfirmation: .zero,
                                         frontAttempts: 0, frontShowing: .milliseconds(200), onSaved: { _ in })
        await viewModel.start()
        viewModel.scannedFront([LabelLine("Ponto Forte"), LabelLine("Syrah")])
        await settle()
        #expect(viewModel.uiModel.liveChips == ["Ponto Forte", "Syrah"])
        #expect(!viewModel.uiModel.isFrontFound)
        try? await Task.sleep(for: .milliseconds(500))
        #expect(viewModel.uiModel.isFrontFound)
    }

    @Test func CELLAR_R16e_aNameOnTextThatIsNoWineLabel_isNotFound_andShowsNoChip() async {
        read.looksLikeLabel = false
        let viewModel = make()
        await viewModel.start()
        viewModel.scannedFront([LabelLine("Ponto Forte")])
        await settle()
        #expect(!viewModel.uiModel.isFrontFound)
        #expect(viewModel.uiModel.liveChips.isEmpty)
    }

    @Test func CELLAR_R16f_everyWine_turnsToTheBackLabel() async {
        let viewModel = make()
        await viewModel.start()
        viewModel.scannedFront([LabelLine("Ponto Forte")])
        await settle()
        #expect(viewModel.uiModel.isFrontFound)
        await viewModel.capture(Data([1]), reading: nil, scan: nil)
        #expect(viewModel.uiModel.step == .back)
    }

    @Test func CELLAR_R16b_theBackLabel_addsItsChips_toTheFronts() async {
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        viewModel.scanned([])
        viewModel.scanned([LabelLine("Syrah", side: .back), LabelLine("14% vol", side: .back)])
        await settle()
        #expect(viewModel.uiModel.liveChips == ["Ponto Forte", "Syrah", "14%"])
    }

    @Test func CELLAR_R16c_theFriendOpenedFrom_comesChosen_othersCanBeAdded_andTheLastOneStays() {
        let viewModel = make()
        viewModel.offerCompanions([ScanCompanion(id: "bia", name: "Bia Rocha"),
                                   ScanCompanion(id: "marina", name: "Marina Lopes"),
                                   ScanCompanion(id: "ana", name: "Ana")], selected: ["marina"])
        #expect(viewModel.companionIDs == ["marina"])
        // The chosen first, then the others by name.
        #expect(viewModel.uiModel.companions.map(\.id) == ["marina", "ana", "bia"])
        #expect(viewModel.uiModel.companions.first?.initials == "ML")
        viewModel.toggleCompanion("bia")
        #expect(viewModel.companionIDs == ["marina", "bia"])
        viewModel.toggleCompanion("marina")
        #expect(viewModel.companionIDs == ["bia"])
        // The last one stays: a wine for friends is read for one at least.
        viewModel.toggleCompanion("bia")
        #expect(viewModel.companionIDs == ["bia"])
        viewModel.toggleCompanion("nobody")
        #expect(viewModel.companionIDs == ["bia"])
    }

    @Test func CELLAR_R16c_theFriendsChosenOnTheMenu_areTheScans_inTheirOrder() {
        let viewModel = make()
        viewModel.offerCompanions([ScanCompanion(id: "bia", name: "Bia"), ScanCompanion(id: "rui", name: "Rui"),
                                   ScanCompanion(id: "ana", name: "Ana")], selected: [], keepsOne: false)
        viewModel.toggleCompanion("rui")
        viewModel.chooseCompanions(["bia", "rui", "nobody"])
        #expect(viewModel.companionIDs == ["rui", "bia"])
        viewModel.chooseCompanions([])
        #expect(viewModel.companionIDs.isEmpty)
    }

    @Test func CELLAR_R16c_whileTheFriendsAreRead_theRowLoads_untilTheyCome() {
        let viewModel = make()
        #expect(!viewModel.uiModel.isLoadingCompanions)
        viewModel.awaitCompanions()
        #expect(viewModel.uiModel.isLoadingCompanions)
        // No friend at all: the loading ends too, and the row goes.
        viewModel.offerCompanions([], selected: [], keepsOne: false)
        #expect(!viewModel.uiModel.isLoadingCompanions)
        #expect(viewModel.uiModel.companions.isEmpty)
    }

    @Test func CELLAR_R16c_fromTheHome_noneIsChosen_andAllCanBeTakenOut() {
        let viewModel = make()
        viewModel.offerCompanions([ScanCompanion(id: "bia", name: "Bia")], selected: [], keepsOne: false) { _, _, _, _ in }
        #expect(viewModel.companionIDs.isEmpty)
        #expect(viewModel.uiModel.companions.map(\.isSelected) == [false])
        viewModel.toggleCompanion("bia")
        viewModel.toggleCompanion("bia")
        #expect(viewModel.companionIDs.isEmpty)
    }

    @Test func CELLAR_R16c_fromTheHome_withFriendsChosen_theWineGoesToThem_notOnPaper() async {
        read.result = .read(Labels.pontoForte)
        let viewModel = make()
        var handed: (wine: String, ids: [String], front: Data?)?
        viewModel.offerCompanions([ScanCompanion(id: "bia", name: "Bia"), ScanCompanion(id: "rui", name: "Rui")],
                                  selected: [], keepsOne: false) { wine, ids, front, _ in
            handed = (wine.id, ids, front)
        }
        viewModel.toggleCompanion("rui")
        viewModel.toggleCompanion("bia")
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        #expect(handed?.wine == Labels.pontoForte.id)
        #expect(handed?.ids == ["rui", "bia"])
        #expect(handed?.front == Data([1]))
        #expect(viewModel.uiModel.isScanOnly)
    }

    @Test func CELLAR_R16c_fromTheHome_withNoFriendChosen_theWineOpensOnPaper() async {
        read.result = .read(Labels.pontoForte)
        let viewModel = make()
        var handed = false
        viewModel.offerCompanions([ScanCompanion(id: "bia", name: "Bia")], selected: [], keepsOne: false) { _, _, _, _ in
            handed = true
        }
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        #expect(!handed)
        #expect(viewModel.uiModel.step == .note)
        #expect(!viewModel.uiModel.isScanOnly)
    }

    @Test func CELLAR_R16b_aFrontTheCameraCannotRead_canBeFilledInByHand() async {
        let viewModel = make()
        await viewModel.start()
        #expect(viewModel.uiModel.step == .front)
        viewModel.fillInByHand()
        #expect(viewModel.uiModel.step == .manual)
    }

    @Test func CELLAR_R16c_withoutCompanions_thereIsNoForRow() {
        #expect(make().uiModel.companions.isEmpty)
    }

    @Test func CELLAR_R16b_theChips_followTheLabelsOrder_withoutRepeats() {
        let facts = LabelFacts(name: "Chianti Classico", producer: "Isole e Olena", vintage: 2010,
                               appellation: "Chianti Classico", region: "Tuscany",
                               grapes: ["Sangiovese", "Canaiolo", "Colorino"], alcohol: 13.5)
        let chips = NewNoteLiveChips.build(facts)
        #expect(chips.first == "Chianti Classico")
        #expect(chips.dropFirst().prefix(4) == ["Isole e Olena", "2010", "Sangiovese", "Canaiolo"])
        #expect(chips.count == 7)
        #expect(chips.last?.hasSuffix("%") == true)
        #expect(NewNoteLiveChips.build(nil).isEmpty)
        // The lines that prove a wine only when nothing before says them.
        #expect(NewNoteLiveChips.build(LabelFacts(name: "Pássaros", appellation: "Vinho Verde DOC"),
                                       provingLines: ["VINHO VERDE", "Quinta do Vale"])
                == ["Pássaros", "Vinho Verde DOC", "Quinta do Vale"])
    }

    @Test func CELLAR_R17_theNoteOpens_beforeTheModelsDishes_whichJoinThePairingsAfter() async throws {
        var wine = Labels.pontoForte
        wine.pairings = ["Grilled lamb"]
        read.result = .read(wine)
        read.dishes = ["Roast lamb", "grilled lamb"]
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        #expect(viewModel.uiModel.step == .note)
        await viewModel.pairingSuggestion?.value
        #expect(read.suggested.map(\.id) == [wine.id])
        #expect(viewModel.uiModel.wine?.pairings == ["Grilled lamb", "Roast lamb"])
        // Part of what was read: the catalog keeps them too, not as a change the person made.
        viewModel.answer(hasTasted: false)
        await viewModel.save()
        let draft = try #require(save.saved.first)
        #expect(draft.wine.pairings == ["Grilled lamb", "Roast lamb"])
        #expect(draft.originalWine == nil)
    }

    @Test func CELLAR_R17_aDishTypedMeanwhile_isNotRepeated() async {
        read.dishes = ["Roast lamb", "Mushroom risotto"]
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        viewModel.addChip("roast lamb", to: .pairings)
        await viewModel.pairingSuggestion?.value
        #expect(viewModel.uiModel.wine?.pairings.suffix(2) == ["roast lamb", "Mushroom risotto"])
    }

    @Test func CELLAR_R17_aScanOnly_doesNotAskForDishes() async {
        read.dishes = ["Roast lamb"]
        let viewModel = NewNoteViewModel(prepareCamera: PrepareCameraStub(.authorized), readLabel: read,
                                         readManual: manual, saveNewNote: save, onScanned: { _ in },
                                         onSaved: { _ in })
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        #expect(viewModel.pairingSuggestion == nil)
        #expect(read.suggested.isEmpty)
    }

    /// Lets the checks started by `scanned` run to their end.
    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }

    @Test func CELLAR_R21_failedReading_backToTheScanner_withTheNotice() async {
        read.result = .failed
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        #expect(viewModel.uiModel.step == .front)
        #expect(viewModel.uiModel.isNotIdentified)
    }

    // MARK: CELLAR-R23 · Preencher à mão

    @Test func CELLAR_R23_noName_fillsTheForm_continueReadsIt() async {
        read.result = .incomplete(LabelFacts(producer: "Ravasqueira"))
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        // CELLAR-R21: the scanner first, with the notice; the button opens the form with what was read.
        #expect(viewModel.uiModel.step == .front)
        viewModel.fillInByHand()
        #expect(viewModel.uiModel.step == .manual)
        #expect(viewModel.uiModel.manualFields.map(\.text).contains("Ravasqueira"))
        #expect(!viewModel.uiModel.canContinue)
        viewModel.updateManual(.name, text: "Ponto Forte")
        #expect(!viewModel.uiModel.canContinue)
        #expect(viewModel.uiModel.mapBasisHint == viewModel.uiModel.resources.mapBasisText)
        viewModel.updateManual(.vintage, text: "20x24")
        viewModel.pickType("Red")
        viewModel.chooseManual(["Syrah"], for: .grapes)
        #expect(viewModel.uiModel.canContinue)
        #expect(viewModel.uiModel.mapBasisHint == nil)
        await viewModel.continueManual()
        #expect(manual.facts.first?.vintage == 2024)
        #expect(manual.facts.first?.type == "Red")
        #expect(viewModel.uiModel.step == .note)
    }

    @Test func CELLAR_R23_emptyName_cannotContinue() async {
        let viewModel = make(.denied)
        await viewModel.start()
        viewModel.fillInByHand()
        viewModel.pickType("Red")
        viewModel.pickOakAging(.upToSix)
        #expect(!viewModel.uiModel.canContinue)
        await viewModel.continueManual()
        #expect(manual.facts.isEmpty)
        viewModel.updateManual(.name, text: "Ponto Forte")
        #expect(viewModel.uiModel.canContinue)
    }

    @Test func CELLAR_R23_aWrongVintageOrAlcohol_saysWhy() async {
        let viewModel = make(.denied)
        await viewModel.start()
        viewModel.fillInByHand()
        viewModel.updateManual(.vintage, text: "1457")
        viewModel.updateManual(.alcohol, text: "40")
        let hints = Dictionary(uniqueKeysWithValues: viewModel.uiModel.manualFields.map { ($0.field, $0.hint) })
        #expect(hints[.vintage]??.contains("1900") == true)
        #expect(hints[.alcohol] ?? nil == viewModel.uiModel.resources.alcoholHintText)
        #expect(hints[.name] ?? nil == nil)
    }

    @Test func CELLAR_R23_theWoodsShow_onceThereIsTimeInOak() async {
        let viewModel = make(.denied)
        await viewModel.start()
        viewModel.fillInByHand()
        #expect(viewModel.uiModel.oakWoodsRow == nil)
        viewModel.pickOakAging(.none)
        #expect(viewModel.uiModel.oakWoodsRow == nil)
        viewModel.pickOakAging(.overTwentyFour)
        viewModel.chooseManual(["French oak"], for: .oakWoods)
        #expect(viewModel.uiModel.oakWoodsRow?.chips.map(\.value) == ["French oak"])
        viewModel.addAward(WineAward(competition: "Robert Parker", points: 95))
        #expect(viewModel.uiModel.awards.count == 1)
        viewModel.removeAward(WineAward(competition: "Robert Parker", points: 95))
        #expect(viewModel.uiModel.awards.isEmpty)
    }

    @Test func CELLAR_R23a_noWineToDrawTheMapFrom_saysWhatIsMissing() async {
        manual.error = ReadManualUseCase.Failure.noMapBasis
        let viewModel = make(.denied)
        await viewModel.start()
        viewModel.fillInByHand()
        viewModel.updateManual(.name, text: "Vinha")
        viewModel.pickType("Red")
        viewModel.chooseManual(["Syrah"], for: .grapes)
        await viewModel.continueManual()
        #expect(viewModel.uiModel.step == .manual)
        #expect(viewModel.uiModel.errorText == viewModel.uiModel.resources.mapBasisText)
    }

    @Test func CELLAR_R23_readingFails_showsAnError_andStays() async {
        manual.wine = nil
        let viewModel = make(.denied)
        await viewModel.start()
        viewModel.fillInByHand()
        viewModel.updateManual(.name, text: "Ponto Forte")
        viewModel.pickType("Red")
        viewModel.chooseManual(["Syrah"], for: .grapes)
        await viewModel.continueManual()
        #expect(viewModel.uiModel.step == .manual)
        #expect(viewModel.uiModel.errorText == viewModel.uiModel.resources.manualErrorText)
    }

    @Test func pickingTheChosenTypeAgain_clearsIt() async {
        let viewModel = make(.denied)
        await viewModel.start()
        viewModel.fillInByHand()
        viewModel.pickType("White")
        #expect(viewModel.uiModel.types.first { $0.isSelected }?.type == "White")
        viewModel.pickType("White")
        #expect(!viewModel.uiModel.types.contains { $0.isSelected })
    }

    // MARK: CELLAR-R19 / R20 · Guardar

    private func atTheNote() async -> NewNoteViewModel {
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
        return viewModel
    }

    @Test func CELLAR_R19_saveNote_savesTheDraft_andTellsTheCellar() async {
        let viewModel = await atTheNote()
        viewModel.answer(hasTasted: true)
        #expect(!viewModel.uiModel.canSave)
        viewModel.pick(.maybe)
        viewModel.updateNote("Plum and pepper.")
        #expect(viewModel.uiModel.canSave)
        await viewModel.save()
        #expect(save.saved.map(\.verdict) == [.maybe])
        #expect(save.saved.map(\.note) == ["Plum and pepper."])
        #expect(save.saved.map(\.photoFront) == [Data([1])])
        #expect(events.saved == 1)
    }

    @Test func CELLAR_R20_addToCellar_savesWantToTry() async {
        let viewModel = await atTheNote()
        viewModel.answer(hasTasted: false)
        await viewModel.save()
        #expect(save.saved.map(\.status) == [.wantToTry])
        #expect(events.saved == 1)
    }

    @Test func saveFails_showsAnError_andKeepsTheNote() async {
        save.error = ReaderStub.Failure.offline
        let viewModel = await atTheNote()
        viewModel.answer(hasTasted: false)
        await viewModel.save()
        #expect(events.saved == 0)
        #expect(viewModel.uiModel.step == .note)
        #expect(viewModel.uiModel.errorText == viewModel.uiModel.resources.saveErrorText)
    }

    @Test func CELLAR_R19_unanswered_savesAsNotYet() async {
        let viewModel = await atTheNote()
        await viewModel.save()
        #expect(save.saved.map(\.status) == [.wantToTry])
        #expect(events.saved == 1)
    }

    @Test func CELLAR_R20_yesWithoutAVerdict_asksForIt_andSavesNothing() async {
        let viewModel = await atTheNote()
        viewModel.answer(hasTasted: true)
        await viewModel.save()
        #expect(save.saved.isEmpty)
        #expect(viewModel.uiModel.errorText == viewModel.uiModel.resources.verdictRequiredText)
        viewModel.pick(.yes)
        #expect(viewModel.uiModel.errorText == nil)
        await viewModel.save()
        #expect(save.saved.map(\.verdict) == [.yes])
    }

    @Test func CELLAR_R17_theLabelIsReadFromTheFullSizeCopies_andTheLightOnesAreKept() async throws {
        let viewModel = make()
        await viewModel.start()
        await viewModel.capture(Data([1]), reading: Data([11]))
        await viewModel.capture(Data([2]), reading: Data([22]))
        let reads = read.reads
        #expect(reads.count == 1)
        #expect(reads.first?.0 == Data([11]))
        #expect(reads.first?.1 == Data([22]))
        // The note keeps the light photo.
        #expect(viewModel.uiModel.photoFront == Data([1]))
    }

    @Test func CELLAR_R17_theBackLabelsScan_goesWithItsPhotoToTheReading() async throws {
        let viewModel = make()
        await viewModel.start()
        var scan = LabelScan()
        scan.add([LabelLine("Castas: Touriga Nacional", side: .back)])
        await viewModel.capture(Data([1]), reading: nil, scan: nil)
        await viewModel.capture(Data([2]), reading: nil, scan: scan)
        #expect(read.scans == [scan])
    }

    @Test func CELLAR_R17_theScan_decidesHowSureEachBackLineIs_andThePhotoIsOneFrameMore() {
        var scan = LabelScan()
        scan.add([LabelLine("Castas: Touriga Nacional", side: .back, confidence: 0.4),
                  LabelLine("Trophy SENTENA COM.", side: .back, confidence: 1)])
        scan.add([LabelLine("Castas: Touriga Nacional", side: .back, confidence: 0.4)])
        let photos = LabelText([LabelLine("COLOSSAL", side: .front, confidence: 1),
                                LabelLine("Castas: Touriga Nacional", side: .back, confidence: 0.5)])
        let text = ReadLabelUseCase.merging(photos, backScan: scan)
        #expect(text.front.map(\.text) == ["COLOSSAL"])
        #expect(text.back.map(\.text) == ["Castas: Touriga Nacional", "Trophy SENTENA COM."])
        #expect(text.back.map(\.confidence) == [0.8, 0.4])
        // No scan: the photos as they were read.
        #expect(ReadLabelUseCase.merging(photos, backScan: nil) == photos)
        #expect(ReadLabelUseCase.merging(photos, backScan: LabelScan()) == photos)
    }

    // MARK: CELLAR-R24

    @Test func CELLAR_R24_theNoteShowsBothPhotos_andReplacesEachIndependently() async {
        let viewModel = await atTheNote()
        #expect(viewModel.uiModel.photoFront == Data([1]))
        #expect(viewModel.uiModel.photoBack == Data([2]))
        viewModel.replacePhoto(Data([5]))
        #expect(viewModel.uiModel.photoFront == Data([5]))
        #expect(viewModel.uiModel.photoBack == Data([2]))
        viewModel.replacePhoto(Data([6]), side: .back)
        #expect(viewModel.uiModel.photoFront == Data([5]))
        #expect(viewModel.uiModel.photoBack == Data([6]))
        #expect(viewModel.uiModel.step == .note)
    }
}

struct NewNoteMatchLinesTests {
    /// A map given by its positions on the ruler, as the lines read it (QUIZ-R04a).
    private func map(_ highs: [PalateAxis: Double]) -> PalateMap {
        PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map {
            ($0, WineRuler.value(atPosition: highs[$0] ?? 3, on: $0))
        }))
    }

    @Test func HOME_R10b_theNewNote_saysHowTheWineSitsWithTheMap_asTheWineSheetDoes() throws {
        var wine = Maps.wine("w", 3)
        wine.profile = map([.body: 9, .oak: 9])
        let palate = map([.body: 8, .acidity: 8])
        let content = NotePaperContent(wine: wine, palate: palate)
        let sheet = PalateMatchUIModel(wine: wine.profile, palate: palate)
        #expect(content.match == sheet.percent)
        #expect(content.matchShared == sheet.shared)
        #expect(content.matchApart == sheet.apart)
        #expect(content.matchShared == "High in body, like your map.")
        #expect(content.matchApart == "More oak than you usually drink.")
    }

    @Test func HOME_R10b_withoutAMap_theNewNoteHasNoLines() {
        let content = NotePaperContent(wine: Maps.wine("w", 5), palate: nil)
        #expect(content.match == nil)
        #expect(content.matchShared == nil)
        #expect(content.matchApart == nil)
    }

    @Test func insights_tellTheGrapeTheRegionAndWhy() {
        var wine = Maps.wine("w", 3)
        wine.grapes = ["Merlot", "Syrah"]
        wine.region = "Alentejo"
        wine.profile = map([.body: 8, .fruit: 8])
        let tasted = (0..<3).map { index in
            CellarEntry(id: "t\(index)", name: "t", region: index == 0 ? "Alentejo" : "Douro", grapes: ["Syrah"],
                        status: .tasted, verdict: .yes, createdAt: Date())
        }
        let content = NotePaperContent(wine: wine, palate: map([.body: 8, .fruit: 8]),
                                       history: TasteHistory(entries: tasted))
        #expect(content.insights.map(\.icon) == [.grape, .region, .palate])
        #expect(content.insights.map(\.category) == ["Grape", "Region", "For you"])
        #expect(content.insights.map(\.tone) == [.liked, .known, .liked])
        #expect(content.insights[0].text == "You like **Syrah**")
        #expect(content.insights[0].detail == "You said yes to 3 of 3")
        #expect(content.insights[1].text == "You know **Alentejo**, but have had little from it")
        #expect(content.insights[1].detail == "1 rated so far")
        #expect(content.insights[2].text == "You'll likely enjoy it")
        #expect(content.insights[2].detail == "High in body and fruit, like your map.")
    }

    @Test func insights_withNothingTasted_sayTheUserDoesNotKnowThem_andNeedTheHistory() {
        var wine = Maps.wine("w", 3)
        wine.grapes = ["Syrah"]
        wine.region = "Alentejo"
        let content = NotePaperContent(wine: wine, palate: nil, history: TasteHistory(entries: []))
        #expect(content.insights.map(\.text) == ["**Syrah** is new to you, worth exploring",
                                                  "**Alentejo** is new to you, worth exploring"])
        #expect(content.insights.map(\.tone) == [.new, .new])
        #expect(content.insights.allSatisfy { $0.detail == nil })
        #expect(NotePaperContent(wine: wine, palate: nil).insights.isEmpty)
    }
}
