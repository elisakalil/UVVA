import Core
import Foundation
import Testing
@testable import CoreUI

/// CELLAR-R13b: a new note on a wine already in the Cellar opens as its saved note, to be edited, with the new photos.
@MainActor
struct NewNoteSavedWineTests {
    let save = SaveNewNoteSpy()

    /// Ponto Forte as the Cellar keeps it: rated Yes 4/5, with a note, old photos and grapes of its own.
    private func saved(id: String = Labels.pontoForte.id, vintage: Int? = 2024) -> CellarEntry {
        CellarEntry(id: id, name: "Ponto Forte", producer: "Ravasqueira", vintage: vintage, type: "Red",
                    grapes: ["Syrah", "Touriga Nacional"], status: .tasted, verdict: .yes, note: "Ripe plums.",
                    photoFront: Data([90]), photoBack: Data([91]), createdAt: Date(timeIntervalSince1970: 0),
                    score: 4)
    }

    private func make(reading wine: Wine, cellar: [CellarEntry], camera: CameraAccess = .authorized,
                      onScanned: ((Wine) -> Void)? = nil) -> NewNoteViewModel {
        NewNoteViewModel(prepareCamera: PrepareCameraStub(camera), readLabel: ReadLabelStub(.read(wine)),
                         readManual: ReadManualStub(wine), saveNewNote: save, cellar: CellarSpy(entries: cellar),
                         readingSettle: .zero, onScanned: onScanned, onSaved: { _ in })
    }

    private func scan(_ viewModel: NewNoteViewModel) async {
        await viewModel.start()
        await viewModel.capture(Data([1]))
        await viewModel.capture(Data([2]))
    }

    @Test func CELLAR_R13b_aWineInTheCellar_opensItsSavedNote_withTheNewPhotos() async throws {
        let viewModel = make(reading: Labels.pontoForte, cellar: [saved()])
        await scan(viewModel)
        #expect(viewModel.uiModel.step == .note)
        #expect(viewModel.uiModel.isEditing)
        #expect(viewModel.uiModel.currentVerdict == .yes)
        #expect(viewModel.uiModel.currentScore == 4)
        #expect(viewModel.uiModel.draftNote == "Ripe plums.")
        #expect(viewModel.uiModel.photoFront == Data([1]))
        #expect(viewModel.uiModel.photoBack == Data([2]))
        #expect(viewModel.uiModel.wine?.grapes == ["Syrah", "Touriga Nacional"])

        await viewModel.save()
        let draft = try #require(save.saved.first)
        #expect(draft.wine.id == Labels.pontoForte.id)
        #expect(draft.verdict == .yes)
        #expect(draft.note == "Ripe plums.")
        #expect(draft.photoFront == Data([1]))
        #expect(draft.replacesNote)
    }

    @Test func CELLAR_R13a_aLabelReadWithoutItsYear_findsTheSavedWine() async throws {
        var read = Labels.pontoForte
        read.id = "ravasqueira-ponto-forte"
        read.vintage = nil
        let viewModel = make(reading: read, cellar: [saved()])
        await scan(viewModel)
        #expect(viewModel.uiModel.isEditing)
        await viewModel.save()
        // The entry is updated, never a second one made.
        #expect(try #require(save.saved.first).wine.id == Labels.pontoForte.id)
    }

    private var ponto2022: Wine {
        var read = Labels.pontoForte
        read.id = "ravasqueira-ponto-forte-2022"
        read.vintage = 2022
        return read
    }

    @Test func CELLAR_R13d_anotherVintage_asksWhetherItIsTheSameWine() async {
        let viewModel = make(reading: ponto2022, cellar: [saved()])
        await scan(viewModel)
        #expect(viewModel.uiModel.step == .note)
        #expect(!viewModel.uiModel.isEditing)
        let question = viewModel.uiModel.vintageQuestion
        #expect(question?.text == "Your cellar already has Ponto Forte 2024. Is it the same wine?")
        #expect(question?.otherText == "No, it’s 2022")
    }

    @Test func CELLAR_R13d_yes_opensTheSavedNote_withTheNewPhotos() async throws {
        let viewModel = make(reading: ponto2022, cellar: [saved()])
        await scan(viewModel)
        await viewModel.answerSameWine(true)
        #expect(viewModel.uiModel.vintageQuestion == nil)
        #expect(viewModel.uiModel.isEditing)
        #expect(viewModel.uiModel.currentVerdict == .yes)
        #expect(viewModel.uiModel.photoFront == Data([1]))
        #expect(viewModel.uiModel.wine?.vintage == 2024)
        await viewModel.save()
        #expect(try #require(save.saved.first).wine.id == Labels.pontoForte.id)
    }

    @Test func CELLAR_R13d_no_keepsANewNote_forThatVintage() async throws {
        let viewModel = make(reading: ponto2022, cellar: [saved()])
        await scan(viewModel)
        await viewModel.answerSameWine(false)
        #expect(viewModel.uiModel.vintageQuestion == nil)
        #expect(!viewModel.uiModel.isEditing)
        #expect(viewModel.uiModel.currentVerdict == nil)
        await viewModel.save()
        #expect(try #require(save.saved.first).wine.id == "ravasqueira-ponto-forte-2022")
    }

    @Test func CELLAR_R13b_aWineNotInTheCellar_isANewNote() async {
        let viewModel = make(reading: Labels.pontoForte, cellar: [])
        await scan(viewModel)
        #expect(viewModel.uiModel.step == .note)
        #expect(!viewModel.uiModel.isEditing)
    }

    @Test func CELLAR_R13b_aWineTypedByHand_findsTheSavedWine() async {
        let viewModel = make(reading: Labels.pontoForte, cellar: [saved()], camera: .denied)
        await viewModel.start()
        viewModel.fillInByHand()
        viewModel.updateManual(.name, text: "Ponto Forte")
        viewModel.updateManual(.producer, text: "Ravasqueira")
        viewModel.pickType("Red")
        viewModel.pickOakAging(.upToSix)
        await viewModel.continueManual()
        #expect(viewModel.uiModel.step == .note)
        #expect(viewModel.uiModel.isEditing)
        #expect(viewModel.uiModel.currentVerdict == .yes)
    }

    @Test func FRI_R12a_aScanOnly_handsTheWineOver_withoutTheCellar() async {
        var scanned: [Wine] = []
        let viewModel = make(reading: Labels.pontoForte, cellar: [saved()], onScanned: { scanned.append($0) })
        await scan(viewModel)
        #expect(scanned.map(\.id) == [Labels.pontoForte.id])
        #expect(!viewModel.uiModel.isEditing)
        #expect(viewModel.uiModel.vintageQuestion == nil)
    }

    @Test func CELLAR_R13b_aWineGiven_thatIsInTheCellar_opensItsSavedNote() async {
        let viewModel = NewNoteViewModel(wine: Labels.pontoForte, prepareCamera: PrepareCameraStub(.authorized),
                                         readLabel: ReadLabelStub(.failed), readManual: ReadManualStub(nil),
                                         saveNewNote: save, cellar: CellarSpy(entries: [saved()]), onSaved: { _ in })
        await viewModel.start()
        #expect(viewModel.uiModel.isEditing)
        #expect(viewModel.uiModel.currentVerdict == .yes)
        // No photo taken: the saved ones stay.
        #expect(viewModel.uiModel.photoFront == Data([90]))
    }
}
