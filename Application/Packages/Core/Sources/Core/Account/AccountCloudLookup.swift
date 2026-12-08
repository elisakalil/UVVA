import Foundation

/// What the user's private iCloud holds of an account.
public struct CloudAccount: Equatable, Sendable {
    public var hasMap: Bool

    public init(hasMap: Bool) {
        self.hasMap = hasMap
    }
}

/// Asks the user's private iCloud directly whether an account is there (ONB-R27b). After a reinstall SwiftData
/// takes from seconds to minutes to bring the Personal store down; this answers without waiting for it.
public protocol AccountCloudLookup: Sendable {
    /// The account of this iCloud: it holds one, whichever provider made it. Nil when there is none. Throws when
    /// iCloud cannot be reached.
    func account() async throws -> CloudAccount?
}
