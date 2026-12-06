import Combine
import Foundation

@MainActor
public final class ProgressViewModel: ProgressViewModelProtocol {
    @Published public private(set) var uiModel: ProgressUIModel
    private let coordinator: any YouCoordinatorProtocol
    /// Where the weekly goal is kept, on this device.
    private let defaults: UserDefaults
    private var content: YouContentModel

    static let weeklyGoalKey = "you.weeklyStudyGoal"
    static let defaultWeeklyGoal = 3

    init(readModel: @escaping () -> YouContentModel, coordinator: any YouCoordinatorProtocol,
         defaults: UserDefaults = .standard) {
        self.coordinator = coordinator
        self.defaults = defaults
        content = readModel()
        uiModel = ProgressPresentationBuilder(weeklyGoal: Self.weeklyGoal(in: defaults)).build(from: content)
    }

    func present(_ model: YouContentModel) {
        content = model
        rebuild()
    }

    public func startCourse() {
        guard uiModel.cta != nil else { return }
        if let id = uiModel.suggestedCourseID { coordinator.openCourse(id) }
        else { coordinator.openLearn() }
    }

    /// A module, from a Progress sheet.
    public func openCourse(_ id: String) {
        coordinator.openCourse(id)
    }

    public func setWeeklyGoal(_ days: Int) {
        guard ProgressPresentationBuilder.goalRange.contains(days) else { return }
        defaults.set(days, forKey: Self.weeklyGoalKey)
        rebuild()
    }

    private func rebuild() {
        uiModel = ProgressPresentationBuilder(weeklyGoal: Self.weeklyGoal(in: defaults)).build(from: content)
    }

    private static func weeklyGoal(in defaults: UserDefaults) -> Int {
        let stored = defaults.integer(forKey: weeklyGoalKey)
        return ProgressPresentationBuilder.goalRange.contains(stored) ? stored : defaultWeeklyGoal
    }
}
