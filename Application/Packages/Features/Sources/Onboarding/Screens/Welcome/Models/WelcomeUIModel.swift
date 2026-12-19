import Foundation
import SwiftUI
import DesignSystem

struct WelcomeUIModel {
    var iCloudAvailable: Bool?
    var isSigningIn = false
    var notice: String?
    var appleUnreachableText = String(localized: "Could not reach Apple. Check your connection and try again.", bundle: .module)
    var googleUnreachableText = String(localized: "Could not reach Google. Check your connection and try again.", bundle: .module)
    /// ONB-R27b: the account is in iCloud and its data is coming to the phone.
    var isRestoring = false
    var restoringText = String(localized: "Bringing your account from iCloud. This can take a minute.", bundle: .module)
    var iCloudUnreachableText = String(localized: "Could not reach iCloud. Check your connection and try again.", bundle: .module)
    var stillArrivingText = String(localized: "Your account is still coming from iCloud. Try again in a minute.", bundle: .module)
    var canSignIn: Bool { iCloudAvailable == true && !isSigningIn }
    var welcomeLetSFindTheWinesText = String(localized: "Welcome. Let's find the wines you'll love.", bundle: .module)
    /// Both buttons need iCloud: the account lives there, whichever provider signs in (ONB-R27a).
    var signInToICloudText = String(localized: "UVVA keeps your account in iCloud. Sign in to iCloud in Settings, then come back.", bundle: .module)
    var uvvaText = String(localized: "UVVA", bundle: .module)
    var appleButton = AppleButtonUIModel()
    var googleButton = GoogleButtonUIModel()
    var agreement = LegalAgreementUIModel()
    /// ONB-R31a: off until the user ticks it.
    var sharesUsageData = false
    var shareUsageDataText = String(localized: "Share anonymous usage data to help improve UVVA", bundle: .module)
}
