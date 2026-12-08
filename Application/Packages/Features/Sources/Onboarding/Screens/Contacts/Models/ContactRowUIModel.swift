import Foundation

struct ContactRowUIModel: Equatable, Identifiable {
    var id: String
    var name: String
    var initials: String
    /// The palate in a line, for contacts on UVVA ("ACIDITY · FRUIT · BODY").
    var note: String?
    var letter: String
    var state: ContactRowState
    /// The number the invite goes to by SMS: the contact's first.
    var phone: String? = nil
    /// "letter-X" on the first contact to invite with that letter, where the A–Z bar jumps to.
    var letterAnchor: String? = nil

    /// The row's place in the list: its letter's anchor, or its own id. Worked out once by the builder, so the lazy
    /// list finds an A–Z target without searching the rows while it draws.
    var scrollID: String { letterAnchor ?? id }
}
