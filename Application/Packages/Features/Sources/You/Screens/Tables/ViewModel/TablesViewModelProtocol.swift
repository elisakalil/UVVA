import Combine

@MainActor
public protocol TablesViewModelProtocol: ObservableObject {
    var uiModel: TablesUIModel { get }
    /// A kept table opens again, read only, over the Friends tab (FRI-R15b).
    func open(_ id: String)
}
