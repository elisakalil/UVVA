import Combine
import Foundation

@MainActor
public protocol LessonPlayerViewModelProtocol: ObservableObject, Identifiable {
    var uiModel: LessonPlayerUIModel { get }
    func back()
    func close()
    func begin()
    func primary()
    /// The Summary's celebration has played: move on as "Next lesson" would, once per opening.
    func autoContinue()
    func closeCertificate()
    func tapOption(_ option: Int)
    func tapWord(_ word: String)
    func tapOrderItem(_ item: Int)
    func tapLeft(_ pair: Int)
    func tapRight(_ pair: Int)
}
