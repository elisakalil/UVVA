import Core
import Testing
@testable import CoreUI

struct WineListReasonTests {
    private let resources = WineListResourcesUIModel()

    /// A map from Quiz answers (0...9), 4 on every axis not given.
    private func map(_ answers: [PalateAxis: Int]) -> PalateMap {
        WineRuler.map(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, answers[$0] ?? 4) }))
    }

    private func pick(_ name: String, type: String = "White", price: Double = 40, grapes: [String] = ["Alvarinho"],
                      region: String? = nil, known: Bool = false, profile: PalateMap,
                      dish: Int? = nil) -> WineListPick {
        let wine = Wine(id: name, name: name, type: type, origin: "", region: region, grapes: grapes, profile: profile)
        let listed = WineListWine(entry: WineListEntry(name: name, price: price, sectionType: type), wine: wine,
                                  isKnown: known)
        return WineListPick(wine: listed, percent: 80, palatePercent: 80, dishPercent: dish, fitsBudget: true)
    }

    private func reason(table: PalateMap? = nil, isTable: Bool = false, dishes: String = "") -> WineListReason {
        WineListReason(resources: resources, table: table, isTable: isTable, dishes: dishes,
                       format: WineListPriceFormat(currency: "€"))
    }

    // MARK: WINELIST-R07 · Por que cada vinho

    @Test func WINELIST_R07_what_theWineSharesWithYou_mostMarkedFirst() {
        let you = map([.fruit: 9, .acidity: 7, .sweetness: 0])
        let traits = WineListReason.shared(you, with: you).map(\.axis)
        #expect(traits.prefix(2) == [.fruit, .sweetness])
        #expect(traits.contains(.acidity))
    }

    @Test func WINELIST_R07_theFirst_saysItSuitsYouBest_whatItIs_andHowItFeels() {
        let you = map([.fruit: 9, .acidity: 8])
        let text = reason(table: you).text(for: pick("Verde", known: true, profile: you), role: .best, best: nil)
        let traits = [resources.traitText(.fruit, high: true)!, resources.traitText(.acidity, high: true)!]
            .formatted(.list(type: .and))
        #expect(text == resources.bestText(taste: resources.tasteText(table: false), traits) + " "
            + resources.feelText(.fruit, high: true)!)
    }

    @Test func WINELIST_R07_aWineByItsGrape_saysWhatTheGrapeUsuallyIs() {
        let you = map([.fruit: 9])
        let text = reason(table: you).text(for: pick("Verde", profile: you), role: .best, best: nil)
        #expect(text.contains(resources.asGrapeText(resources.traitText(.fruit, high: true)!, "Alvarinho")))
    }

    @Test func WINELIST_R07_theCheaperOne_saysHowMuchLess() {
        let you = map([.fruit: 9])
        let best = pick("Best", price: 60, known: true, profile: you)
        let text = reason(table: you).text(for: pick("Cheap", price: 35, known: true, profile: you), role: .cheaper,
                                           best: best)
        #expect(text.hasPrefix(resources.sameStyleText(resources.traitText(.fruit, high: true)!, for: "25 €")))
    }

    @Test func WINELIST_R07_theDifferentOne_saysWhatItIsInstead() {
        let you = map([.fruit: 9])
        let best = pick("Best", profile: you)
        let red = pick("Red", type: "Red", grapes: ["Baga"], profile: you)
        let text = reason(table: you).text(for: red, role: .different, best: best)
        #expect(text.hasPrefix(resources.insteadOfText(resources.typeText("Red").lowercased(),
                                                       resources.typeText("White").lowercased())))
    }

    @Test func WINELIST_R07_nothingIsSaidAgainstAWine() {
        let you = map([.body: 1])
        let heavy = map([.body: 9])
        let text = reason(table: you).text(for: pick("Heavy", known: true, profile: heavy), role: .best, best: nil)
        // Nothing shared: it says it suits you best and what it is, never that it is more than you like.
        #expect(text.hasPrefix(resources.bestText(taste: resources.tasteText(table: false))))
        #expect(text.contains(resources.feelText(.body, high: true)!))
    }

    @Test func WINELIST_R07_aWineKnownOnlyByItsType_isAGuess() {
        let you = map([.fruit: 9])
        let text = reason(table: you).text(for: pick("House", grapes: [], profile: you), role: .rest, best: nil)
        #expect(text == resources.guessText(resources.typeText("White").lowercased()))
    }

    @Test func WINELIST_R07_theDish_isSaidWhenItFits() {
        let you = map([.fruit: 9])
        let text = reason(table: you, dishes: "fish").text(for: pick("Verde", profile: you, dish: 80), role: .best,
                                                           best: nil)
        #expect(text.hasSuffix(resources.goesWithText("fish")))
    }
}
