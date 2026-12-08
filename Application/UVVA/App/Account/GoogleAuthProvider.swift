import AuthenticationServices
import Core
import Foundation

/// Sign in with Google (ONB-R29): Google's page in the system web sheet, then the code traded for the ID token.
/// While the Google Cloud project is in testing, only its test users get past Google's page.
struct GoogleAuthProvider {
    func signIn() async throws -> AuthIdentity? {
        let flow = GoogleSignIn()
        guard let callback = try await GoogleWebSession().run(url: flow.authorizationURL, scheme: flow.callbackScheme),
              let code = try flow.code(from: callback) else { return nil }
        let (data, response) = try await URLSession.shared.data(for: flow.tokenRequest(code: code))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try flow.identity(fromTokenResponse: data)
    }
}

/// The system web sheet on Google's page. Nil when the person closes it (ONB-R38).
@MainActor
private final class GoogleWebSession: NSObject, ASWebAuthenticationPresentationContextProviding {
    /// Kept until the sheet answers: a session let go closes its sheet.
    private var session: ASWebAuthenticationSession?

    func run(url: URL, scheme: String) async throws -> URL? {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callback: .customScheme(scheme)) { callback, error in
                if let error {
                    if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                        continuation.resume(returning: nil)
                    } else {
                        continuation.resume(throwing: error)
                    }
                } else {
                    continuation.resume(returning: callback)
                }
            }
            session.presentationContextProvider = self
            self.session = session
            if !session.start() { continuation.resume(throwing: URLError(.cannotLoadFromNetwork)) }
        }
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated { .keyWindow }
    }
}
