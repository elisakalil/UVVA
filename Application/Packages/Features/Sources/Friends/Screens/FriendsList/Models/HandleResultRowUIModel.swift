import Foundation

/// FRI-R07c: the person found by their handle, with "Add", or "Added" once asked.
struct HandleResultRowUIModel: Identifiable, Equatable {
    var id: String
    var name: String
    /// "@marina".
    var handleText: String
    var signature: String
    var photo: Data?
    var isRequested: Bool
    /// They already asked the user: the row offers to accept.
    var hasAsked: Bool
}
