import Foundation

/// The foot of a step: a button, the feedback with "Continue" once a question is checked, or nothing while a
/// question that answers on the tap waits for it.
enum PlayerFooterUIModel: Equatable {
    case button(title: String, isEnabled: Bool)
    case hidden
    case feedback(FeedbackUIModel)
}
