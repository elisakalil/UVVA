import Foundation

struct ConfirmUIModel {
    let kind: ConfirmKind
    /// Only signing out has one: on deleting, the title says it all.
    var eyebrow: String? {
        kind == .signOut ? String(localized: "Sign out", bundle: .module) : nil
    }
    var title: String {
        kind == .signOut ? String(localized: "Sign out of UVVA?", bundle: .module)
                         : String(localized: "Delete your account?", bundle: .module)
    }
    var message: String {
        kind == .signOut
            ? String(localized: "Your palate map, cellar and certificates stay saved to your account.", bundle: .module)
            : String(localized: "This permanently removes your palate map, cellar, tables and certificates. It cannot be undone.", bundle: .module)
    }
    var confirm: String {
        kind == .signOut ? String(localized: "Sign out", bundle: .module) : String(localized: "Delete my account", bundle: .module)
    }
    var cancel: String {
        kind == .signOut ? String(localized: "Cancel", bundle: .module) : String(localized: "Keep my account", bundle: .module)
    }
    /// What VoiceOver reads while only the grapes are on the sheet.
    var working: String {
        kind == .signOut ? String(localized: "Signing out", bundle: .module) : String(localized: "Deleting your account", bundle: .module)
    }

}
