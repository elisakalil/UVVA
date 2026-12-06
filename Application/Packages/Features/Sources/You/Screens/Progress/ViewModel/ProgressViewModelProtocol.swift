import Combine
import Core
import Foundation

@MainActor
public protocol ProgressViewModelProtocol: ObservableObject {
    var uiModel: ProgressUIModel { get }
    func startCourse()
    func openCourse(_ id: String)
    func setWeeklyGoal(_ days: Int)
}
