import Combine
import Core
import Foundation

@MainActor
public protocol SettingsViewModelProtocol: ObservableObject {
    var uiModel: SettingsUIModel { get }
    associatedtype EditNameModel: EditNameViewModelProtocol
    var editName: EditNameModel { get }
    associatedtype EditHandleModel: EditHandleViewModelProtocol
    var editHandle: EditHandleModel { get }
    associatedtype EditPhoneModel: EditPhoneViewModelProtocol
    var editPhone: EditPhoneModel { get }
    associatedtype EditPhotoModel: EditPhotoViewModelProtocol
    var editPhoto: EditPhotoModel { get }
    associatedtype ReminderModel: ReminderViewModelProtocol
    var reminder: ReminderModel { get }
    associatedtype CertificatesModel: CertificatesViewModelProtocol
    var certificates: CertificatesModel { get }
    associatedtype TablesModel: TablesViewModelProtocol
    var tables: TablesModel { get }
    func setMapPublic(_ isPublic: Bool) async
    /// YOU-R22a: "Share usage data", kept on this device.
    var sharesUsageData: Bool { get }
    func setSharesUsageData(_ shares: Bool)
    func signOut() async
    func deleteAccount() async
    func dismissDeleteFailure()
}
