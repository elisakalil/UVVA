import Combine
import Core
import Foundation

@MainActor
public protocol WineListViewModelProtocol: ObservableObject {
    var uiModel: WineListUIModel { get }
    /// Checks the camera and reads the palates and recipes the ranking needs.
    func start() async
    /// A page of the list: `photo` is read at full size; with wines, straight to "What's on the table?" (WINELIST-R03).
    func capture(_ photo: Data) async
    /// One screen back: from the questions to the camera, from the wines to the questions.
    func back()
    func toggleDish(_ id: String)
    func toggleType(_ type: String)
    func chooseBudget(_ id: String)
    func togglePerson(_ id: String)
    /// "Tell me what to order" (WINELIST-R07).
    func showPicks()
    /// "Add to Cellar" on a wine (WINELIST-R08).
    func addToCellar(_ id: String)
}
