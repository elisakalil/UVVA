import Combine
import Core
import Foundation

@MainActor
public protocol EditHandleViewModelProtocol: ObservableObject {
    var uiModel: EditHandleUIModel { get }
    func prepare()
    func updateHandle(_ handle: String)
    func saveHandle() async -> Bool
}
