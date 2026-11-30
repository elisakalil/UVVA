import Core
import Testing
@testable import CoreUI

struct WineListQuestionsTests {
    private func wine(_ name: String, type: String) -> WineListWine {
        let profile = PalateMap(Dictionary(uniqueKeysWithValues: PalateAxis.allCases.map { ($0, 4.0) }))
        let wine = Wine(id: name, name: name, type: type, origin: "", grapes: ["Alvarinho"], profile: profile)
        return WineListWine(entry: WineListEntry(name: name, price: 40, sectionType: type), wine: wine, isKnown: false)
    }

    private func types(_ state: WineListState) -> [WineListChipUIModel] {
        var model = WineListUIModel()
        WineListPresentationBuilder(state: state, resources: model.resources).build(into: &model)
        return model.types
    }

    // MARK: WINELIST-R06 · O tipo

    @Test func WINELIST_R06_everyType_shows_thoseNotOnTheList_disabled() {
        var state = WineListState()
        state.add([wine("A", type: "Red"), wine("B", type: "White")])
        let chips = types(state)
        #expect(chips.map(\.id) == NewNoteResourcesUIModel.types)
        #expect(chips.filter(\.isEnabled).map(\.id) == ["Red", "White"])
    }

    @Test func WINELIST_R06_oneTypeAtMost_isSelected() {
        var state = WineListState()
        state.add([wine("A", type: "Red"), wine("B", type: "White")])
        state.type = "White"
        #expect(types(state).filter(\.isSelected).map(\.id) == ["White"])
    }
}
