import Core
import Foundation
import Match
import Testing
@testable import Cellar

@MainActor
struct NoteViewModelTests {
    private let tasted = CellarEntry(id: "ponto-forte", name: "Ponto Forte", producer: "Ravasqueira", vintage: 2024,
                                     type: "Red", region: "Alentejo", origin: "Vinho Regional Alentejano, Portugal",
                                     grapes: ["Syrah", "Viognier"], status: .tasted, verdict: .yes, note: "Dry.",
                                     createdAt: .now)
    private let now = Date(timeIntervalSince1970: 1_793_000_000) // 2026

    private func make(_ entry: CellarEntry? = nil, wine: Wine? = nil, maps: MapsSpy? = nil,
                      cellar: CellarSpy? = nil, delete: DeleteNoteSpy = DeleteNoteSpy(),
                      onChange: @escaping (Bool) -> Void = { _ in }, onClose: @escaping () -> Void = {},
                      onEdit: @escaping (CellarEntry, Wine) -> Void = { _, _ in }) -> NoteViewModel {
        NoteViewModel(entry: entry ?? tasted, loadNote: NoteLoaderStub(wine: wine), deleteNote: delete, maps: maps,
                      cellar: cellar, now: { [now] in now }, onChange: onChange, onClose: onClose, onEdit: onEdit)
    }

    // MARK: A wine and you

    @Test func insights_waitForTheCellar_thenTellTheGrapeTheRegionAndWhy() async {
        let others = (0..<3).map { index in
            CellarEntry(id: "s\(index)", name: "S", region: "Douro", grapes: ["Syrah"], status: .tasted,
                        verdict: .yes, createdAt: .now)
        }
        let viewModel = make(maps: MapsSpy(map: Maps.flat(5)), cellar: CellarSpy(entries: [tasted] + others))
        #expect(viewModel.uiModel.insights.isEmpty)
        await viewModel.load()
        let model = viewModel.uiModel
        #expect(model.match != nil)
        #expect(model.insights.map(\.icon) == [.grape, .region, .palate])
        // Syrah: this note and three more, all Yes. Alentejo: this note only.
        #expect(model.insights[0].text == "You like **Syrah**")
        #expect(model.insights[0].detail == "You said yes to 4 of 4")
        #expect(model.insights[1].text == "You know **Alentejo**, but have had little from it")
    }

    // MARK: CELLAR-R26 · Conteúdo

    @Test func CELLAR_R26_showsTheWineAsTheHomeSheetDoes() throws {
        let model = make().uiModel
        let content = try #require(model.content)
        #expect(content.title == "Ponto Forte")
        #expect(content.eyebrow == "Ravasqueira")
        #expect(content.facts.map(\.label) == ["Origin", "Producer", "Style", "Vintage", "Grapes", "Notes"])
        #expect(content.facts.map(\.value) == ["Vinho Regional Alentejano, Portugal", "Ravasqueira", "Red",
                                                "2024 · 2 years", "Syrah, Viognier", ""])
        #expect(model.note == "Dry.")
        #expect(model.coverTag == "Yes")
        // No map read yet: no match.
        #expect(content.percentage == nil)
    }

    @Test func CELLAR_R26_theCatalogAndTheMap_fillTheMatchAndHowToServe() async throws {
        var wine = Maps.wine("ponto-forte", 9)
        wine.serving = 16...18
        wine.howToServe = "Just below room temperature."
        wine.pairings = ["Lamb", "Cheese"]
        let model = make(wine: wine, maps: MapsSpy(map: Maps.flat(5)))
        await model.load()
        let content = try #require(model.uiModel.content)
        #expect(content.servingTemperature == "16–18 °C")
        #expect(content.howToServe == "Just below room temperature.")
        #expect(content.pairings == "Lamb, Cheese")
        #expect(content.profile == wine.profile)
        #expect(content.percentage != nil)
        #expect(content.sharedLine != nil)
        #expect(content.apartLine != nil)
        #expect(content.palate == Maps.flat(5))
    }

    @Test func CELLAR_R26_theEntrysOwnCopy_comesBeforeTheCatalog() async throws {
        var entry = tasted
        entry.wineNotes = "Cherry"
        entry.classification = "Alentejo DOC · 13.5% abv"
        entry.pairings = ["Cheese"]
        var wine = Maps.wine("ponto-forte", 9)
        wine.note = "plum"
        wine.pairings = ["Lamb"]
        let model = make(entry, wine: wine)
        await model.load()
        let content = try #require(model.uiModel.content)
        #expect(content.facts.suffix(2).map(\.label) == ["Grapes", "Notes"])
        #expect(content.facts.suffix(2).map(\.value) == ["Syrah, Viognier", "Cherry"])
        #expect(content.pairings == "Cheese")
        #expect(content.certificate?.headline == "Authentic Alentejo")
        #expect(content.certificate?.subline == "Alentejo DOC")
    }

    // MARK: CELLAR-R30 · Certificação

    @Test func CELLAR_R30_aWineWithNothingThatCertifiesIt_hasNoCard() async throws {
        let model = make(tasted, wine: Maps.wine("ponto-forte", 9))
        await model.load()
        #expect(try #require(model.uiModel.content).certificate == nil)
    }

    @Test func CELLAR_R30_aSavedNote_showsTheTopItWasSavedWith_whateverTheCatalogLearntSince() async throws {
        var entry = tasted
        entry.classification = "Alentejo DOC"
        entry.awards = [WineAward(competition: "Feira da Vila", medal: .bronze)]
        entry.certificateTop = 9
        var wine = Maps.wine("ponto-forte", 9)
        wine.awards = [WineAward(competition: "Decanter World Wine Awards", medal: .gold, year: 2023)]
        let model = make(entry, wine: wine)
        await model.load()
        let certificate = try #require(model.uiModel.content?.certificate)
        #expect(certificate.headline == "Among the top 9% of the world's wines")
        #expect(certificate.sections.first { $0.title == "Awards" }?.lines == ["Bronze · Feira da Vila"])
    }

    @Test func CELLAR_R30_aSavedTop_thatRestedOnCameraNoise_isWorkedOutAgain() async throws {
        var entry = tasted
        entry.classification = "Vinho Regional Lisboa"
        entry.awards = [WineAward(competition: "SENTENA COM.", medal: .trophy)]
        entry.certificateTop = 1
        let model = make(entry, wine: Maps.wine("ponto-forte", 9))
        await model.load()
        let certificate = try #require(model.uiModel.content?.certificate)
        // Not the kept 1 %: only the regional label remains, outside the top.
        #expect(certificate.headline == "Regional wine from Lisboa")
        #expect(certificate.sections.first { $0.title == "Awards" } == nil)
    }

    @Test func CELLAR_R30_aTopCard_endsAnAwardOnce_andShowsNoEstimate() async throws {
        var entry = tasted
        entry.classification = "Alentejo DOC"
        entry.designation = "Reserva"
        entry.awards = [WineAward(competition: "Concurso Int. de Vinhos.", medal: .trophy)]
        entry.certificateTop = 1
        let model = make(entry, wine: Maps.wine("ponto-forte", 9))
        await model.load()
        let certificate = try #require(model.uiModel.content?.certificate)
        #expect(certificate.subline?.contains("Trophy · Concurso Int. de Vinhos.") == true)
        #expect(certificate.subline?.contains("..") == false)
        #expect(!certificate.sections.map(\.title).contains("How UVVA estimates it"))
    }

    @Test func CELLAR_R30_aSavedNoteWithoutATop_isWorkedOutFromTheNotesOwnSignals() async throws {
        var entry = tasted
        entry.classification = "Alentejo DOC"
        entry.awards = []
        entry.certificateTop = 0
        var wine = Maps.wine("ponto-forte", 9)
        wine.awards = [WineAward(competition: "Decanter World Wine Awards", medal: .gold, year: 2023)]
        wine.designation = "Reserva"
        let model = make(entry, wine: wine)
        await model.load()
        let certificate = try #require(model.uiModel.content?.certificate)
        // The note's own DOC, not the catalog's gold and Reserva learnt since: outside the top.
        #expect(certificate.headline == "Authentic Alentejo")
        #expect(certificate.subline == "Alentejo DOC")
    }

    @Test func CELLAR_R30_theEntrysAwards_reachTheCard_andTheDOCSaysWhatItRequires() async throws {
        var entry = tasted
        entry.classification = "Alentejo DOC"
        entry.designation = "Reserva"
        entry.awards = [WineAward(competition: "Mundus Vini", medal: .gold, year: 2022)]
        var wine = Maps.wine("ponto-forte", 9)
        wine.appellationInsight = "The Alentejo's own rules."
        let model = make(entry, wine: wine)
        await model.load()
        let certificate = try #require(model.uiModel.content?.certificate)
        // The card leads with the top and says what it rests on.
        #expect(certificate.headline == "Among the top 1% of the world's wines")
        #expect(certificate.subline == "DOC · Reserva · Gold · Mundus Vini · 2022")
        #expect(certificate.sections.map(\.title) == ["Appellation", "Legal term", "Awards"])
        #expect(certificate.sections[0].value == "Alentejo DOC")
        // What the appellation means, from the guide, in place of the catalog's line: its place, grapes and method.
        #expect(certificate.sections[0].lines.map { $0.prefix { $0 != " " } } == ["**Region:**", "**Grapes:**", "**Method:**"])
        #expect(certificate.sections[0].lines.contains("The Alentejo's own rules.") == false)
        #expect(certificate.sections[2].lines == ["Gold · Mundus Vini · 2022"])
    }

    // MARK: CELLAR-R27 · Editar

    @Test func CELLAR_R27_edit_opensTheNewNote_withTheEntryAndTheWineAsShown() async throws {
        var edited: (CellarEntry, Wine)?
        var wine = Maps.wine("ponto-forte", 9)
        wine.serving = 16...18
        let model = make(wine: wine, onEdit: { edited = ($0, $1) })
        await model.load()
        model.edit()
        let (entry, shown) = try #require(edited)
        #expect(entry == tasted)
        #expect(shown.name == "Ponto Forte")
        #expect(shown.grapes == ["Syrah", "Viognier"])
        #expect(shown.serving == 16...18)
    }

    // MARK: CELLAR-R28 · Apagar

    @Test func CELLAR_R28_delete_asksFirst_thenLeaves() async {
        let delete = DeleteNoteSpy()
        var deleted = false, closed = false
        let model = make(delete: delete, onChange: { deleted = $0 }, onClose: { closed = true })
        model.askToDelete()
        #expect(model.uiModel.isConfirmingDelete)
        await model.confirmDelete()
        #expect(delete.deleted == ["ponto-forte"])
        #expect(deleted)
        #expect(closed)
    }

    @Test func CELLAR_R28_cancel_keepsTheNote() {
        let delete = DeleteNoteSpy()
        let model = make(delete: delete)
        model.askToDelete()
        model.cancelDelete()
        #expect(!model.uiModel.isConfirmingDelete)
        #expect(delete.deleted.isEmpty)
    }
}

@MainActor
struct NoteUseCaseTests {
    private let entry = CellarEntry(id: "a", name: "A", status: .tasted, verdict: .yes, createdAt: .now)

    // MARK: CELLAR-R28 · Apagar retira a avaliação

    @Test func CELLAR_R28_delete_takesTheRatingOut() async throws {
        let cellar = CellarSpy(), recalculate = RecalculateSpy()
        try await DeleteNoteUseCase(cellar: cellar, recalculate: recalculate).execute(entry)
        #expect(await cellar.deletes == ["a"])
        #expect(recalculate.calls.first?.0 == "a")
        #expect(recalculate.calls.first?.1 == nil)
    }

    @Test func CELLAR_R28_delete_takesTheScannedWineToo() async throws {
        let catalog = LabelCatalogStub([])
        try await DeleteNoteUseCase(cellar: CellarSpy(), recalculate: RecalculateSpy(), catalog: catalog)
            .execute(entry)
        #expect(await catalog.forgotten == ["a"])
    }

    @Test func delete_aNotYet_leavesTheMap() async throws {
        let recalculate = RecalculateSpy()
        let notYet = CellarEntry(id: "a", name: "A", status: .wantToTry, createdAt: .now)
        try await DeleteNoteUseCase(cellar: CellarSpy(), recalculate: recalculate).execute(notYet)
        #expect(recalculate.calls.isEmpty)
    }

    // MARK: CELLAR-R29 · Recalcular o mapa

    @Test func CELLAR_R29_rewritesTheHistoryWithoutTheRating() async throws {
        let a = Maps.wine("a", 9)
        let quiz = MapChange(date: Date(timeIntervalSince1970: 0), cause: .quiz, values: Maps.flat(4).values)
        let rated = MapChange(date: Date(timeIntervalSince1970: 1), cause: .rating(wineKey: "a", verdict: .yes),
                              values: MapUpdate.apply(.yes, wine: a.profile, to: Maps.flat(4)).map.values)
        let maps = MapsSpy(history: [quiz, rated])
        try await RecalculateMapUseCase(history: maps, rewriter: maps, wines: WinesStub(wines: ["a": a]))
            .execute(changing: "a", to: nil)
        #expect(await maps.rewritten == [[quiz]])
    }

    @Test func ratedBeforeTheLastQuiz_leavesTheMap() async throws {
        let quiz = MapChange(date: .now, cause: .quiz, values: Maps.flat(4).values)
        let maps = MapsSpy(history: [quiz])
        try await RecalculateMapUseCase(history: maps, rewriter: maps, wines: WinesStub(wines: [:]))
            .execute(changing: "a", to: .no)
        #expect(await maps.rewritten.isEmpty)
    }
}
