import Core
import Foundation

/// FRI-R07c: the account found by a handle typed in the search, who is not a friend yet.
struct HandleMatch: Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var handle: String
    var map: PalateMap
    var photo: Data?
}

/// FRI-R07c: where a search by handle stands.
enum HandleSearch: Equatable, Sendable {
    case none
    case searching(String)
    case found(HandleMatch)
    case notFound(String)
}
