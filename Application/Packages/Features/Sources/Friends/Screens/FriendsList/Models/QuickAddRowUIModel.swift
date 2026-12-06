import Foundation

/// A Quick add suggestion (FRI-R07): Add (FRI-R08) and "Not now" (FRI-R09). Once asked, it leaves the strip.
struct QuickAddRowUIModel: Identifiable, Equatable {
    var id: String
    var name: String
    var signature: String
    var photo: Data?
}
