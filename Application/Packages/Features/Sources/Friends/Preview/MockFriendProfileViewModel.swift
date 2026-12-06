#if DEBUG
import Combine
import Core
import Foundation

/// Marina, with the bottles worked out, for previews.
final class MockFriendProfileViewModel: FriendProfileViewModelProtocol {
    let id = "marina"
    @Published private(set) var uiModel = FriendProfileUIModel()

    init(tab: FriendProfileTab = .compatibility, isTableOpen: Bool = false) {
        var model = FriendProfileUIModel()
        model.tab = tab
        model.name = "Marina Alves"
        model.signature = "ACIDITY · FRUIT · BODY"
        model.compatibilityText = "82%"
        model.friendChart = [0.4, 0.6, 0.3, 0.3, 0.2, 0.2, 0.85, 0.75]
        model.userChart = [0.3, 0.5, 0.4, 0.3, 0.4, 0.1, 0.75, 0.65]
        model.strongAxes = [6, 7]
        model.caption = "Strongest on floral and spice, quietest on oak."
        model.likedGrapesTitle = "Grapes Marina likes"
        model.likedGrapes = ["Touriga Nacional", "Sangiovese", "Riesling", "Alvarinho"]
        model.likedRegionsTitle = "Marina likes wines from this region"
        model.likedRegions = ["Douro", "Chianti Classico", "Mosel"]
        model.matchTitle = "82% match with Marina Alves"
        model.matchCaption = "match with Marina Alves"
        model.overlapPhrase = "You both like fruit that stands out in the glass and tannin in measure. The biggest difference is in oak."
        model.compareRows = [
            FriendCompareRowUIModel(name: "Acidity", verdict: "Close", mineLevel: 7, theirsLevel: 8, isSame: false),
            FriendCompareRowUIModel(name: "Fruit", verdict: "Same", mineLevel: 6, theirsLevel: 6, isSame: true),
            FriendCompareRowUIModel(name: "Oak", verdict: "Apart", mineLevel: 4, theirsLevel: 2, isSame: false)
        ]
        model.dinnerTitle = "The perfect dinner for You & Marina Alves"
        model.guestsText = "You & Marina Alves"
        model.bottles = [
            TableBottleUIModel(id: "1", courseText: "Starter", wineName: "Alvarinho", producer: "Soalheiro",
                               axisText: "Acidity",
                               why: "With grilled sardines, the wine's acidity balances the salt in the dish. Just how you both like it: lively acidity that makes your mouth water.",
                               dishTitle: "Grilled sardines", grapes: ["Alvarinho"], region: "Vinho Verde"),
            TableBottleUIModel(id: "2", courseText: "Main", wineName: "Chianti Classico", producer: "Isole e Olena",
                               axisText: "Fruit",
                               why: "With mushroom risotto, the deep, savoury flavour of the dish would make a firm wine bitter, and this one is soft.",
                               dishTitle: "Mushroom risotto", grapes: ["Sangiovese", "Canaiolo"], region: "Chianti Classico"),
            TableBottleUIModel(id: "3", courseText: "Dessert", wineName: "10 Year Tawny", producer: "Graham's",
                               axisText: "Fruit",
                               why: "With pastel de nata, the wine is as sweet as the dish, so neither turns bitter.",
                               dishTitle: "Pastel de nata", grapes: ["Touriga Nacional", "Tinta Roriz"], region: "Douro")
        ]
        model.recipes = [
            TableRecipeUIModel(id: "1", courseText: "Starter", wineText: "Alvarinho, Soalheiro", title: "Grilled sardines",
                               why: "Salt and char want the wine's acidity.", servesText: "Serves 4 · 25 min",
                               ingredients: ["8 sardines, gutted", "1 lemon", "Coarse salt"],
                               steps: ["Salt the sardines for 10 minutes.", "Grill over high heat, 3 minutes a side."])
        ]
        model.isTableOpen = isTableOpen
        model.canPin = true
        uiModel = model
    }

    func load() async {}
    func togglePin() async {
        uiModel.isPinned.toggle()
        uiModel.notice = uiModel.isPinned ? "Marina Alves now stays pinned to the Home" : nil
    }
    func selectTab(_ tab: FriendProfileTab) {}
    func setTable() async { uiModel.isTableOpen = true }
    func closeTable() { uiModel.isTableOpen = false }
    func saveTable() async { uiModel.isTableSaved = true }
    func openSavedTable(_ id: String) {}
    func closeSavedTable() {}
    func deleteSavedTable() async {}
    func toggleCourse(_ course: TableCourse) {}
    func pickFood(_ food: DinnerPreferences.Food) {}
    func toggleInSeason() {}
    func pickTime(_ time: DinnerPreferences.Time) {}
    func askToRemove() {}
    func cancelRemoval() {}
    func confirmRemoval() async {}
    func openWine(_ id: String) {}
    func openTableWine(_ id: String) {}
    func closeWine() {}
    func loadWineSendStatus(_ wineID: String) async {}
    func sendWine() async {}
    func addWineToCellar() {}
    func wineDismissed() {}
    func scanWine() {}
    func closeScanner() {}
    func scannerDismissed() {}
    func openShare() {}
    func closeShare() {}
    func close() {}
}
#endif
