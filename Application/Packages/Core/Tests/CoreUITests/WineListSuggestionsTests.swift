import Core
import Testing
@testable import CoreUI

struct WineListSuggestionsTests {
    private func pick(_ name: String, type: String, price: Double, grapes: [String] = ["Alvarinho"],
                      known: Bool = false, fits: Bool = true) -> WineListPick {
        let profile = PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, 4.0) }))
        let wine = Wine(id: name, name: name, type: type, origin: "", grapes: grapes, profile: profile)
        let listed = WineListWine(entry: WineListEntry(name: name, price: price, sectionType: type), wine: wine,
                                  isKnown: known)
        return WineListPick(wine: listed, percent: 80, palatePercent: 80, dishPercent: nil, fitsBudget: fits)
    }

    // MARK: WINELIST-R07 · Três sugestões

    @Test func WINELIST_R07_three_eachForItsOwnReason() {
        let picks = [pick("Best", type: "White", price: 40), pick("Next", type: "White", price: 45),
                     pick("Cheap", type: "White", price: 25), pick("Red", type: "Red", price: 38, grapes: ["Baga"])]
        let chosen = WineListPresentationBuilder.suggestions(from: picks)
        #expect(chosen.map(\.pick.wine.entry.name) == ["Best", "Cheap", "Red"])
        #expect(chosen.map(\.role) == [.best, .cheaper, .different])
    }

    @Test func WINELIST_R07_withNothingCheaperOrDifferent_theNextBest() {
        let picks = [pick("Best", type: "White", price: 40), pick("Next", type: "White", price: 45),
                     pick("Third", type: "White", price: 50)]
        let chosen = WineListPresentationBuilder.suggestions(from: picks)
        #expect(chosen.map(\.role) == [.best, .also, .another])
    }

    @Test func WINELIST_R07_aWineKnownOnlyByItsType_isNeverSuggested() {
        let picks = [pick("Best", type: "White", price: 40), pick("House", type: "White", price: 20, grapes: [])]
        let chosen = WineListPresentationBuilder.suggestions(from: picks)
        #expect(chosen.map(\.pick.wine.entry.name) == ["Best"])
    }

    @Test func WINELIST_R07_everyWineShows_theSuggestionsFirst_thenTheRestAsRanked() {
        let picks = [pick("Best", type: "White", price: 40), pick("Next", type: "White", price: 45),
                     pick("Cheap", type: "White", price: 25), pick("Red", type: "Red", price: 38, grapes: ["Baga"]),
                     pick("House", type: "White", price: 20, grapes: []), pick("Last", type: "White", price: 60)]
        let ordered = WineListPresentationBuilder.ordered(from: picks)
        #expect(ordered.map(\.pick.wine.entry.name) == ["Best", "Cheap", "Red", "Next", "House", "Last"])
        #expect(ordered.map(\.role) == [.best, .cheaper, .different, .rest, .rest, .rest])
    }

    // MARK: WINELIST-R07 · O card em foco

    @Test func WINELIST_R07_theCard_showsTheMatch_andWhatTheReadingFound() throws {
        let profile = PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, 4.0) }))
        let wine = Wine(id: "w", name: "Valduga", vintage: 2021, type: "Sparkling", origin: "", region: "Serra Gaúcha",
                        country: "Brazil", grapes: ["Chardonnay", "Pinot Noir"], profile: profile)
        let listed = WineListWine(entry: WineListEntry(name: "Casa Valduga Premium Brut", price: 150,
                                                       sectionType: "Sparkling"), wine: wine, isKnown: false)
        var state = WineListState()
        state.picks = [WineListPick(wine: listed, percent: 87, palatePercent: 87, dishPercent: nil, fitsBudget: true)]
        let resources = WineListResourcesUIModel()
        var model = WineListUIModel()
        WineListPresentationBuilder(state: state, resources: resources).build(into: &model)
        let card = try #require(model.wines.first)
        #expect(card.match == resources.matchText(87))
        #expect(card.facts.prefix(5) == [resources.typeText("Sparkling"), "Chardonnay", "Pinot Noir", "Serra Gaúcha",
                                         WineListPresentationBuilder.countryName("Brazil")])
        #expect(card.facts.contains("2021"))
        #expect(card.facts.last == card.price)
    }

    @Test func WINELIST_R07_theVintage_isNotRepeated_whenTheNamePrintsIt() {
        let profile = PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, 4.0) }))
        let wine = Wine(id: "w", name: "Tempos", vintage: 2021, type: "White", origin: "", profile: profile)
        let listed = WineListWine(entry: WineListEntry(name: "Tempos de Góes Sauvignon Blanc 2021"), wine: wine,
                                  isKnown: false)
        let facts = WineListPresentationBuilder(state: WineListState(), resources: WineListResourcesUIModel())
            .facts(of: listed)
        #expect(!facts.contains("2021"))
    }
}
