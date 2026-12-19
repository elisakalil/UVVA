import Core
import Foundation
import Combine
import OSLog

@MainActor
public final class SettingsViewModel: SettingsViewModelProtocol {
    @Published public private(set) var uiModel: SettingsUIModel
    @Published public private(set) var sharesUsageData: Bool
    public let editName: EditNameViewModel
    public let editHandle: EditHandleViewModel
    public let editPhone: EditPhoneViewModel
    public let editPhoto: EditPhotoViewModel
    public let reminder: ReminderViewModel
    public let certificates: CertificatesViewModel
    public let tables: TablesViewModel

    private let onProfileSaved: (Profile) -> Void
    private let readModel: () -> YouContentModel
    private let coordinator: any YouCoordinatorProtocol
    private let setMapPublicUseCase: any SetMapPublicUseCaseProtocol
    private let signOutUseCase: any SignOutUseCaseProtocol
    private let deleteAccountUseCase: any DeleteAccountUseCaseProtocol
    private let consent: any AnalyticsConsent
    private let logger = Logger(subsystem: "app.uvva", category: "you")
    private var deleteFailureTask: Task<Void, Never>?
    static let deleteFailureDuration = Duration.seconds(6)

    init(readModel: @escaping () -> YouContentModel, onProfileSaved: @escaping (Profile) -> Void, coordinator: any YouCoordinatorProtocol,
         setMapPublicUseCase: any SetMapPublicUseCaseProtocol,
         signOutUseCase: any SignOutUseCaseProtocol, deleteAccountUseCase: any DeleteAccountUseCaseProtocol,
         editName: EditNameViewModel, editHandle: EditHandleViewModel, editPhone: EditPhoneViewModel,
         editPhoto: EditPhotoViewModel,
         reminder: ReminderViewModel, certificates: CertificatesViewModel, tables: TablesViewModel,
         consent: any AnalyticsConsent = InMemoryAnalyticsConsent()) {
        self.consent = consent
        sharesUsageData = consent.sharesUsageData
        self.readModel = readModel
        self.onProfileSaved = onProfileSaved
        self.coordinator = coordinator
        self.setMapPublicUseCase = setMapPublicUseCase
        self.signOutUseCase = signOutUseCase
        self.deleteAccountUseCase = deleteAccountUseCase
        self.editName = editName
        self.editHandle = editHandle
        self.editPhone = editPhone
        self.editPhoto = editPhoto
        self.reminder = reminder
        self.certificates = certificates
        self.tables = tables
        uiModel = SettingsPresentationBuilder().build(from: readModel())

    }


    func present(_ model: YouContentModel) {
        var presentation = SettingsPresentationBuilder().build(from: model)
        presentation.notice = uiModel.notice
        presentation.isWorking = uiModel.isWorking
        presentation.deleteFailed = uiModel.deleteFailed
        uiModel = presentation
        certificates.present(model)
        tables.present(model)
    }

    public func setMapPublic(_ isPublic: Bool) async {
        guard let profile = readModel().profile else { return }
        do {
            onProfileSaved(try await setMapPublicUseCase.execute(isPublic, profile: profile, map: readModel().map))
        } catch {
            uiModel.notice = uiModel.yourChangesCouldNotBeText
        }
    }

    public func setSharesUsageData(_ shares: Bool) {
        consent.setSharesUsageData(shares)
        sharesUsageData = consent.sharesUsageData
    }

    public func signOut() async {
        guard !uiModel.isWorking else { return }
        uiModel.isWorking = true
        defer { uiModel.isWorking = false }
        await signOutUseCase.execute()
        coordinator.signOut()
    }

    /// When nothing could be deleted, the card at the foot of the screen says so (YOU-R27).
    public func deleteAccount() async {
        guard !uiModel.isWorking else { return }
        dismissDeleteFailure()
        guard let profile = readModel().profile else {
            logger.error("Account not deleted: no profile loaded")
            showDeleteFailure()
            return
        }
        uiModel.isWorking = true
        uiModel.notice = nil
        defer { uiModel.isWorking = false }
        do {
            try await deleteAccountUseCase.execute(profile)
            coordinator.accountDeleted()
        } catch {
            logger.error("Account not deleted: \(String(describing: error), privacy: .public)")
            showDeleteFailure()
        }
    }

    public func dismissDeleteFailure() {
        deleteFailureTask?.cancel()
        deleteFailureTask = nil
        if uiModel.deleteFailed { uiModel.deleteFailed = false }
    }

    /// The card leaves on its own after a few seconds, like the notices of the Home.
    private func showDeleteFailure() {
        deleteFailureTask?.cancel()
        uiModel.deleteFailed = true
        deleteFailureTask = Task { [weak self] in
            try? await Task.sleep(for: Self.deleteFailureDuration)
            guard !Task.isCancelled else { return }
            self?.uiModel.deleteFailed = false
        }
    }
}
