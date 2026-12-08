import Combine
import Core
import Foundation
import Match
import Testing
@testable import Home

@MainActor
private final class LoaderSpy: LoadHomeUseCaseProtocol {
    private(set) var calls = 0
    func execute() async throws -> HomeLoadResultModel {
        calls += 1
        return HomeLoadResultModel(model: .full, inviteLink: nil)
    }
}

/// Holds the read of the Home until released, so a change can come while it runs.
@MainActor
private final class GatedLoader: LoadHomeUseCaseProtocol {
    private(set) var calls = 0
    var holds = false
    private var gate: CheckedContinuation<Void, Never>?
    func execute() async throws -> HomeLoadResultModel {
        calls += 1
        if holds { await withCheckedContinuation { gate = $0 } }
        return HomeLoadResultModel(model: .full, inviteLink: nil)
    }
    func release() { holds = false; gate?.resume(); gate = nil }
}

@MainActor
private struct NoCellar: AddWineToCellarUseCaseProtocol {
    func execute(_ wine: Wine) async throws {}
}

// MARK: HOME-R10c · Só o que segue o mapa

@MainActor
struct HomeMatchRefreshTests {
    private let loader = LoaderSpy()
    let palate = PalateStateStub()
    let ranking = WineRankingSpy()

    private func loadedViewModel() async -> HomeViewModel {
        let model = HomeViewModel(loadHomeUseCase: loader, loadPalateStateUseCase: palate, rankWinesUseCase: ranking,
                                  addWineToCellarUseCase: NoCellar(),
                                  coordinator: HomeCoordinator(onOpenCourse: { _ in }, onOpenLearn: { _ in }),
                                  now: Date.init, calendar: .current, curtainDuration: .zero, reflowDuration: .zero)
        await model.load()
        return model
    }

    /// The closest new wine to the map: the first of the ranked list "Choose yourself" reads.
    private func topOfList(_ model: HomeViewModel) -> Wine? {
        guard case let .chooseYourWine(list) = model.uiModel.content?.cards.first(where: { $0.kind == "chooseYourWine" }) else { return nil }
        return list.wines.first
    }

    private func glassMap(_ model: HomeViewModel) -> GlassMapCardModel? {
        guard case let .glassMap(card) = model.uiModel.content?.cards.first(where: { $0.kind == "glassMap" }) else { return nil }
        return card
    }

    private func palateWines(_ model: HomeViewModel) -> [Wine] {
        guard case let .winesForPalate(suggestions) = model.uiModel.content?.cards.first(where: { $0.kind == "winesForPalate" }) else { return [] }
        return suggestions.map(\.wine)
    }

    @Test func HOME_R10c_theMapMoved_onlyTheMatchIsReadAgain_underTheCurtain() async throws {
        let model = await loadedViewModel()
        let other = try #require(HomeContentModel.full.catalog.first { $0.id != topOfList(model)?.id })
        var curtain: [Bool] = []
        let subscription = model.$uiModel.map(\.isRefreshingMatches).removeDuplicates().sink { curtain.append($0) }
        defer { subscription.cancel() }

        palate.state.palateMap = other.profile
        await model.refreshMatches()

        #expect(loader.calls == 1)
        #expect(ranking.calls == 1)
        #expect(topOfList(model)?.id == other.id)
        #expect(model.uiModel.content?.palateMap == other.profile)
        // Down, up while the wines are read, down again with the new cards.
        #expect(curtain == [false, true, false])
    }

    @Test func HOME_R10c_newCardsSettleUnderTheCurtain_beforeItLifts() async throws {
        let model = await loadedViewModel()
        let before = try #require(topOfList(model))
        let other = try #require(HomeContentModel.full.catalog.first { $0.id != before.id })
        var whileLoading: [String] = []
        let subscription = model.$uiModel.sink { ui in
            guard ui.isRefreshingMatches, case let .chooseYourWine(list)? = ui.content?.cards.first(where: { $0.kind == "chooseYourWine" }),
                  let first = list.wines.first, whileLoading.last != first.id else { return }
            whileLoading.append(first.id)
        }
        defer { subscription.cancel() }

        palate.state.palateMap = other.profile
        await model.refreshMatches()

        // The new cards come in while the curtain is still down, so the page reflows behind it; the curtain lifts
        // only afterwards, on cards that no longer move.
        #expect(whileLoading == [before.id, other.id])
        #expect(topOfList(model)?.id == other.id)
        #expect(model.uiModel.isRefreshingMatches == false)
    }

    @Test func HOME_R10c_nothingTheMatchFollowsChanged_noCurtainAndNoRanking() async throws {
        let model = await loadedViewModel()
        var raised = false
        let subscription = model.$uiModel.sink { if $0.isRefreshingMatches { raised = true } }
        defer { subscription.cancel() }

        // A note that only changed its text.
        await model.refreshMatches()

        #expect(!raised)
        #expect(ranking.calls == 0)
        #expect(loader.calls == 1)
    }

    @Test func HOME_R23_aWineThatWentToTheCellar_leavesTheList_withoutCurtainOrRanking() async throws {
        let model = await loadedViewModel()
        let listed = try #require(palateWines(model).first)
        var raised = false
        let subscription = model.$uiModel.sink { if $0.isRefreshingMatches { raised = true } }
        defer { subscription.cancel() }

        palate.state.cellarWineKeys = [listed.id]
        await model.refreshMatches()

        #expect(!raised)
        #expect(ranking.calls == 0)
        #expect(loader.calls == 1)
        #expect(model.uiModel.cellarWineKeys == [listed.id])
        #expect(!palateWines(model).contains { $0.id == listed.id })
    }

    @Test func HOME_R10c_aRatingThatLeftTheMapWhereItWas_rebuildsTheList_withoutRanking() async throws {
        let model = await loadedViewModel()
        palate.state.ratedVerdicts = ["alvarinho": .maybe]
        await model.refreshMatches()
        #expect(ranking.calls == 0)
        #expect(loader.calls == 1)
        #expect(model.uiModel.ratedVerdicts == ["alvarinho": .maybe])
    }

    @Test func HOME_R10c_notesChanged_areReadOnce_whenTheHomeIsShownAgain_underEveryCurtain() async throws {
        let model = await loadedViewModel()

        // Shown again with nothing changed: nothing is read.
        await model.loadIfNeeded()
        #expect(loader.calls == 1)
        #expect(!model.uiModel.isReloading)

        // Three notes rated or deleted in the Cellar: the cards go under their curtains at once, nothing is read.
        model.palateChanged()
        model.palateChanged()
        model.palateChanged()
        #expect(model.uiModel.isReloading)
        #expect(loader.calls == 1)

        // Back on the Home: the whole Home is read once, and the curtains lift with the new cards.
        var curtain: [Bool] = []
        let subscription = model.$uiModel.map(\.isReloading).removeDuplicates().sink { curtain.append($0) }
        defer { subscription.cancel() }
        await model.loadIfNeeded()
        #expect(loader.calls == 2)
        #expect(palate.calls == 0)
        #expect(curtain == [true, false])

        await model.loadIfNeeded()
        #expect(loader.calls == 2)
    }

    @Test func HOME_R10c_aChangeBeforeTheFirstRead_raisesNoCurtain() async {
        let model = HomeViewModel(loadHomeUseCase: loader, loadPalateStateUseCase: palate, rankWinesUseCase: ranking,
                                  addWineToCellarUseCase: NoCellar(),
                                  coordinator: HomeCoordinator(onOpenCourse: { _ in }, onOpenLearn: { _ in }),
                                  now: Date.init, calendar: .current, curtainDuration: .zero)
        model.palateChanged()
        #expect(!model.uiModel.isReloading)
        await model.loadIfNeeded()
        #expect(loader.calls == 1)
        #expect(!model.uiModel.isReloading)
    }

    @Test func HOME_R10c_aChangeDuringARead_keepsTheCurtainsUp_untilItIsRead() async {
        let gated = GatedLoader()
        let model = HomeViewModel(loadHomeUseCase: gated, loadPalateStateUseCase: palate, rankWinesUseCase: ranking,
                                  addWineToCellarUseCase: NoCellar(),
                                  coordinator: HomeCoordinator(onOpenCourse: { _ in }, onOpenLearn: { _ in }),
                                  now: Date.init, calendar: .current, curtainDuration: .zero)
        await model.load()

        gated.holds = true
        let reading = Task { await model.reload() }
        while gated.calls < 2 { await Task.yield() }
        // The note changes while the Home is being read: the read in flight does not cover it.
        model.palateChanged()
        gated.release()
        await reading.value
        #expect(model.uiModel.isReloading)

        await model.loadIfNeeded()
        #expect(gated.calls == 3)
        #expect(!model.uiModel.isReloading)
    }

    @Test func aNewNote_readsTheWholeHomeAgain_underEveryCurtain() async throws {
        let model = await loadedViewModel()
        var curtain: [Bool] = []
        var cardsWhileLoading = 0
        let subscription = model.$uiModel.sink { ui in
            if ui.isReloading { cardsWhileLoading = ui.content?.cards.count ?? 0 }
        }
        let curtainSubscription = model.$uiModel.map(\.isReloading).removeDuplicates().sink { curtain.append($0) }
        defer { subscription.cancel(); curtainSubscription.cancel() }

        await model.reload()

        #expect(loader.calls == 2)
        // Down, up while the Home is read, down again with the new cards.
        #expect(curtain == [false, true, false])
        // The cards stay in their place under the curtain.
        #expect(cardsWhileLoading > 0)
        #expect(model.uiModel.content != nil)
    }

    /// HOME-R06: a note deleted in the Cellar leaves the map with the matches, without reading the Home again, ranking
    /// or a curtain.
    @Test func HOME_R06_aTastedWineThatLeftTheCellar_leavesTheMap_withoutCurtainOrRanking() async throws {
        let model = await loadedViewModel()
        let before = try #require(glassMap(model))
        #expect(before.wines == HomeContentModel.full.tasted.count)
        var raised = false
        let subscription = model.$uiModel.sink { if $0.isRefreshingMatches { raised = true } }
        defer { subscription.cancel() }

        palate.state.tasted = Array(HomeContentModel.full.tasted.dropFirst())
        await model.refreshMatches()

        #expect(!raised)
        #expect(ranking.calls == 0)
        #expect(loader.calls == 1)
        #expect(glassMap(model)?.wines == before.wines - 1)
    }

    @Test func aNewNote_beforeTheFirstLoad_readsTheHomeWithoutCurtain() async {
        let model = HomeViewModel(loadHomeUseCase: loader, loadPalateStateUseCase: palate, rankWinesUseCase: ranking,
                                  addWineToCellarUseCase: NoCellar(),
                                  coordinator: HomeCoordinator(onOpenCourse: { _ in }, onOpenLearn: { _ in }),
                                  now: Date.init, calendar: .current, curtainDuration: .zero)
        var raised = false
        let subscription = model.$uiModel.sink { if $0.isReloading { raised = true } }
        defer { subscription.cancel() }

        await model.reload()

        #expect(!raised)
        #expect(loader.calls == 1)
        #expect(model.uiModel.content != nil)
    }

    @Test func HOME_R10c_beforeTheFirstLoad_theWholeHomeIsRead() async {
        let model = HomeViewModel(loadHomeUseCase: loader, loadPalateStateUseCase: palate, rankWinesUseCase: ranking,
                                  addWineToCellarUseCase: NoCellar(),
                                  coordinator: HomeCoordinator(onOpenCourse: { _ in }, onOpenLearn: { _ in }),
                                  now: Date.init, calendar: .current, curtainDuration: .zero)
        await model.refreshMatches()
        #expect(loader.calls == 1)
        #expect(palate.calls == 0)
        #expect(model.uiModel.content != nil)
    }
}
