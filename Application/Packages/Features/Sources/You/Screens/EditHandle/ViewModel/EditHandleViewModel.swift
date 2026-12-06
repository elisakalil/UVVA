import Combine
import Core
import Foundation

@MainActor
public final class EditHandleViewModel: EditHandleViewModelProtocol {
    @Published public private(set) var uiModel = EditHandleUIModel()
    private let onProfileSaved: (Profile) -> Void
    private let readModel: () -> YouContentModel
    private let saveHandleUseCase: any SaveHandleUseCaseProtocol

    init(readModel: @escaping () -> YouContentModel, onProfileSaved: @escaping (Profile) -> Void,
         saveHandleUseCase: any SaveHandleUseCaseProtocol) {
        self.readModel = readModel
        self.onProfileSaved = onProfileSaved
        self.saveHandleUseCase = saveHandleUseCase
    }

    public func prepare() {
        let handle = readModel().profile?.handle
        uiModel.handle = handle ?? ""
        uiModel.savedHandle = handle
        uiModel.notice = nil
    }

    /// As typed, with the `@` and the capitals taken away, so the field shows the handle as it will be kept.
    public func updateHandle(_ handle: String) {
        uiModel.handle = Handle.normalized(handle)
        uiModel.notice = nil
    }

    public func saveHandle() async -> Bool {
        guard uiModel.canSave else { return false }
        uiModel.isSaving = true
        uiModel.notice = nil
        defer { uiModel.isSaving = false }
        do {
            onProfileSaved(try await saveHandleUseCase.execute(uiModel.normalized, map: readModel().map))
            return true
        } catch HandleRegistry.ChangeError.taken {
            uiModel.notice = uiModel.takenText
            return false
        } catch {
            uiModel.notice = uiModel.yourChangesCouldNotBeText
            return false
        }
    }
}
