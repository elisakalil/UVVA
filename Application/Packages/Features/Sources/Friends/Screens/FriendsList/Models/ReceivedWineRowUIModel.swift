import Foundation

/// A wine a friend sent (FRI-R11c), as a ticket in the "Sent to you" strip: the wine's name, "from Marina", and how
/// well the wine matches the user's map.
struct ReceivedWineRowUIModel: Identifiable, Equatable {
    var id: String
    /// "Marina sent you a wine", read by VoiceOver.
    var title: String
    /// "from Marina", under the wine's name.
    var fromText: String
    var wineName: String
    /// "87%", the wine's match with the user's map, as when it is opened; nil before the user has a map.
    var matchText: String?
}
