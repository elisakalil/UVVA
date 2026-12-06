import Core
import Foundation

/// YOU-R14b: the handle, typed without the `@`, and what is wrong with it as it is typed.
public struct EditHandleUIModel {
    var handle = ""
    var savedHandle: String?
    var isSaving = false
    var notice: String?

    var normalized: String { Handle.normalized(handle) }
    var problem: Handle.Problem? { Handle.problem(with: normalized) }
    var canSave: Bool { problem == nil && normalized != savedHandle && !isSaving }
    var validationMessage: String {
        switch problem {
        case .tooShort, .tooLong: String(localized: "From 3 to 20 characters", bundle: .module)
        case .invalidCharacters: String(localized: "Only letters, numbers, . and _", bundle: .module)
        case .reserved: String(localized: "That one is reserved", bundle: .module)
        case nil: String(localized: "Friends can find you by it", bundle: .module)
        }
    }

    var yourHandleText = String(localized: "Your handle", bundle: .module)
    var saveText = String(localized: "Save", bundle: .module)
    var takenText = String(localized: "Someone already has that handle. Try another.", bundle: .module)
    var yourChangesCouldNotBeText = String(localized: "Your changes could not be saved. Try again.", bundle: .module)
}
