import AuthenticationServices
import UIKit

extension ASPresentationAnchor {
    /// The window the Apple and Google sign-in sheets open over.
    @MainActor static var keyWindow: ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }
}
