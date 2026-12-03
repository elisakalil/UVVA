import Combine

@MainActor
public final class TablesViewModel: TablesViewModelProtocol {
    @Published public private(set) var uiModel = TablesUIModel()
    private let coordinator: any YouCoordinatorProtocol

    init(readModel: @escaping () -> YouContentModel, coordinator: any YouCoordinatorProtocol) {
        self.coordinator = coordinator
        present(readModel())
    }

    func present(_ model: YouContentModel) {
        uiModel.rows = TablesPresentationBuilder().build(from: model)
    }

    public func open(_ id: String) { coordinator.openTable(id) }
}
