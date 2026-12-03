import Core
import Foundation
import Testing
@testable import Cellar

@MainActor
struct CellarViewModelTests {
    private func make(_ entries: [CellarEntry], preferences: PreferencesStub = PreferencesStub()) async -> CellarViewModel {
        let model = makeUnloaded(entries, preferences: preferences)
        await model.load()
        return model
    }

    private func makeUnloaded(_ entries: [CellarEntry], preferences: PreferencesStub = PreferencesStub()) -> CellarViewModel {
        CellarViewModel(loadCellar: CellarLoaderStub(entries: entries), preferences: preferences,
                        noteSavedDuration: .milliseconds(10)) { entry, owner in
            NoteViewModel(entry: entry, loadNote: NoteLoaderStub(), deleteNote: DeleteNoteSpy(),
                          onChange: { _ in }, onClose: { [weak owner] in owner?.closeNote() })
        }
    }

    private let douro = [Entries.entry("vale-meao", type: "Red", region: "Douro", verdict: .yes),
                         Entries.entry("redoma", type: "White", region: "Douro")]

    // MARK: CELLAR-R05 · Vazio

    @Test func CELLAR_R05_emptyCellar_filtersAreInactive() async {
        let model = await make([])
        #expect(model.uiModel.state == .empty)
        #expect(!model.uiModel.areFiltersEnabled)
        model.openFilter(.type)
        #expect(model.uiModel.filterSheet == nil)
    }

    // MARK: Pré-carregamento

    @Test func beforeTheFirstRead_showsNeitherTheEmptyStateNorWines() {
        #expect(makeUnloaded(douro).uiModel.state == .idle)
    }

    @Test func prefetch_readsTheWines_andTheBannerIsAlreadyThere() async {
        let preferences = PreferencesStub()
        let model = makeUnloaded(douro, preferences: preferences)
        await model.prefetch()
        #expect(model.uiModel.state == .items)
        #expect(model.uiModel.isBannerVisible)
        #expect(!preferences.isBannerDismissed)
    }

    @Test func prefetch_ofAnEmptyCellar_showsTheEmptyState() async {
        let model = makeUnloaded([])
        await model.prefetch()
        #expect(model.uiModel.state == .empty)
    }

    @Test func firstVisitSharesPrefetchAndSaveReadsOnlyTheChangedEntry() async throws {
        let loader = CellarLoaderProbe(initial: douro, saved: Entries.entry("new", at: 1))
        let model = CellarViewModel(loadCellar: loader, preferences: PreferencesStub()) { entry, owner in
            NoteViewModel(entry: entry, loadNote: NoteLoaderStub(), deleteNote: DeleteNoteSpy(),
                          onChange: { _ in }, onClose: { [weak owner] in owner?.closeNote() })
        }

        async let prefetch: Void = model.prefetch()
        async let visit: Void = model.load()
        _ = await (prefetch, visit)
        #expect(await loader.collectionReads == 1)

        model.newNoteSaved("new")
        for _ in 0..<100 where model.uiModel.items.first?.id != "new" {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(model.uiModel.items.map(\.id) == ["new", "vale-meao", "redoma"])
        #expect(await loader.entryReads == ["new"])
        #expect(await loader.collectionReads == 1)
    }

    // MARK: CELLAR-R07 · Vista guardada

    @Test func CELLAR_R07_firstOpen_isTheGrid() async {
        #expect(await make(douro).uiModel.viewMode == .grid)
    }

    @Test func CELLAR_R07_listChosen_opensInListNextTime() async {
        let preferences = PreferencesStub()
        let first = await make(douro, preferences: preferences)
        first.selectViewMode(.list)
        #expect(first.uiModel.viewMode == .list)
        #expect(await make(douro, preferences: preferences).uiModel.viewMode == .list)
    }

    // MARK: CELLAR-R10 · Filtros

    @Test func CELLAR_R10_pickingAValue_filtersTheItems() async {
        let model = await make(douro)
        model.openFilter(.type)
        model.pick("White")
        #expect(model.uiModel.items.map(\.id) == ["redoma"])
        #expect(model.uiModel.chips.first { $0.facet == .type }?.label == "White")
        #expect(model.uiModel.isFiltered)
    }

    @Test func pickingTheSameValue_turnsTheFilterOff() async {
        let model = await make(douro)
        model.openFilter(.type)
        model.pick("White")
        model.pick("White")
        #expect(model.uiModel.items.count == 2)
        #expect(!model.uiModel.isFiltered)
    }

    @Test func anyValue_clearsTheOpenFilter_andClosesTheSheet() async {
        let model = await make(douro)
        model.openFilter(.type)
        model.pick("White")
        model.clearOpenFilter()
        #expect(model.uiModel.filterSheet == nil)
        #expect(model.uiModel.items.count == 2)
    }

    @Test func clear_removesEveryFilter() async {
        let model = await make(douro)
        model.openFilter(.type)
        model.pick("Red")
        model.openFilter(.region)
        model.pick("Douro")
        model.clearFilters()
        #expect(!model.uiModel.isFiltered)
        #expect(model.uiModel.items.count == 2)
    }

    // MARK: CELLAR-R11, R12 · Pesquisa

    @Test func CELLAR_R11_search_showsTheCountAndRows() async {
        let model = await make(douro)
        model.updateQuery("douro")
        #expect(model.uiModel.isSearching)
        #expect(model.uiModel.searchCount == "2 wines")
        #expect(model.uiModel.searchResults.count == 2)
    }

    @Test func CELLAR_R12_cancel_backToTheCellarWithoutSearch() async {
        let model = await make(douro)
        model.updateQuery("Rioja")
        #expect(model.uiModel.searchResults.count == 2)
        #expect(model.uiModel.searchCount == "Closest to “Rioja”")
        model.updateQuery("")
        #expect(!model.uiModel.isSearching)
        #expect(model.uiModel.items.count == 2)
    }

    // MARK: Banner

    @Test func banner_staysUntilTheUserClosesIt() async throws {
        let preferences = PreferencesStub()
        for _ in 0..<3 {
            let model = await make(douro, preferences: preferences)
            #expect(model.uiModel.isBannerVisible)
            try await Task.sleep(for: .milliseconds(50))
            await model.load()
            #expect(model.uiModel.isBannerVisible)
        }
    }

    @Test func banner_closed_neverComesBack() async {
        let preferences = PreferencesStub()
        let model = await make(douro, preferences: preferences)
        model.dismissBanner()
        #expect(!model.uiModel.isBannerVisible)
        #expect(preferences.isBannerDismissed)
        await model.load()
        #expect(!model.uiModel.isBannerVisible)
        #expect(!(await make(douro, preferences: preferences)).uiModel.isBannerVisible)
    }

    @Test func banner_neverShowsOnAnEmptyCellar() async {
        let preferences = PreferencesStub()
        #expect(!(await make([], preferences: preferences)).uiModel.isBannerVisible)
    }

    // MARK: CELLAR-R13 · Abrir e voltar

    @Test func CELLAR_R13_open_andBack() async {
        let model = await make(douro)
        model.openNote("redoma")
        #expect(model.note?.id == "redoma")
        // The sheet, dragged down.
        model.closeNote()
        #expect(model.note == nil)
    }

    @Test func CELLAR_R27_edit_closesTheNote_thenOpensTheNewNote() async {
        var opened: [(String, String)] = []
        let model = CellarViewModel(loadCellar: CellarLoaderStub(entries: douro), preferences: PreferencesStub(),
                                    onEditNote: { opened.append(($0.id, $1.name)) }) { entry, owner in
            NoteViewModel(entry: entry, loadNote: NoteLoaderStub(), deleteNote: DeleteNoteSpy(),
                          onChange: { _ in }, onClose: {},
                          onEdit: { [weak owner] entry, wine in owner?.editNote(entry, wine: wine) })
        }
        await model.load()
        model.openNote("redoma")
        for _ in 0..<100 where model.note?.uiModel.isReadingPhotos == true {
            try? await Task.sleep(for: .milliseconds(5))
        }
        model.note?.edit()
        #expect(model.note == nil)
        // The new note waits for the sheet to be gone.
        #expect(opened.isEmpty)
        model.noteDismissed()
        #expect(opened.map(\.0) == ["redoma"])
        // Closed without Edit, nothing opens.
        model.openNote("redoma")
        model.closeNote()
        model.noteDismissed()
        #expect(opened.count == 1)
    }

    @Test func open_anUnknownWine_doesNothing() async {
        let model = await make(douro)
        model.openNote("nope")
        #expect(model.note == nil)
    }
}

private actor CellarLoaderProbe: LoadCellarUseCaseProtocol {
    let initial: [CellarEntry]
    let saved: CellarEntry
    private(set) var collectionReads = 0
    private(set) var entryReads: [String] = []

    init(initial: [CellarEntry], saved: CellarEntry) {
        self.initial = initial
        self.saved = saved
    }

    func execute() async throws -> [CellarEntry] {
        collectionReads += 1
        try await Task.sleep(for: .milliseconds(15))
        return initial
    }

    func entry(_ wineKey: String) async throws -> CellarEntry? {
        entryReads.append(wineKey)
        return saved.id == wineKey ? saved : nil
    }
}
