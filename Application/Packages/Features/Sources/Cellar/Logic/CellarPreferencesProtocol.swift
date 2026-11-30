import Foundation

/// What the Cellar keeps on this device only (ARCHITECTURE §2.1, `UserDefaults`).
@MainActor
public protocol CellarPreferencesProtocol: AnyObject {
    /// The view the Cellar opens with (CELLAR-R07).
    var viewMode: CellarViewMode { get set }
    /// The user closed the Cellar's banner: it does not come back.
    var isBannerDismissed: Bool { get set }
}
