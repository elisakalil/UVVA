import CryptoKit
import Foundation

/// One run of Sign in with Google (ONB-R29), without Google's SDK: the system web sheet opens Google's page,
/// Google answers on the app's scheme with a one-time code, and the code is traded for the ID token that names
/// the person (OAuth 2.0 for native apps, with PKCE). Only `openid profile` is asked: the account has no e-mail.
public struct GoogleSignIn: Sendable {
    /// The iOS OAuth client "UVVA iOS" of the UVVA project in Google Cloud (Google Auth Platform › Clients).
    public static let uvvaClientID = "266169029722-lm9c7ndnr6hd478vgqp3cl76b5dlu148.apps.googleusercontent.com"

    public enum Failure: Error, Equatable {
        /// The answer does not belong to this run.
        case wrongState
        case noCode
        /// Google said no for a reason other than the person refusing.
        case refused(String)
        /// The token is missing, unreadable or not meant for UVVA.
        case badToken
    }

    public let clientID: String
    /// Kept by the app and sent only at the token step, so a code caught on the way is useless (PKCE).
    let verifier: String
    let state: String

    public init(clientID: String = GoogleSignIn.uvvaClientID) {
        self.init(clientID: clientID, verifier: Self.randomToken(), state: Self.randomToken())
    }

    init(clientID: String, verifier: String, state: String) {
        self.clientID = clientID
        self.verifier = verifier
        self.state = state
    }

    /// Google answers iOS clients on the client id reversed: `com.googleusercontent.apps.<number>-<id>`.
    public var callbackScheme: String {
        clientID.split(separator: ".").reversed().joined(separator: ".")
    }

    var redirectURI: String { "\(callbackScheme):/oauth2redirect" }

    /// Google's page, where the person picks the account.
    public var authorizationURL: URL {
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid profile"),
            URLQueryItem(name: "code_challenge", value: Self.challenge(for: verifier)),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "prompt", value: "select_account"),
        ]
        return components.url!
    }

    /// The code in Google's answer. Nil when the person said no on Google's page (ONB-R38).
    public func code(from callback: URL) throws -> String? {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state else { throw Failure.wrongState }
        if let error = value("error") {
            if error == "access_denied" { return nil }
            throw Failure.refused(error)
        }
        guard let code = value("code"), !code.isEmpty else { throw Failure.noCode }
        return code
    }

    /// Trades the code for the tokens. iOS clients have no secret: the verifier stands in for it.
    public func tokenRequest(code: String) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let fields = [("code", code), ("client_id", clientID), ("redirect_uri", redirectURI),
                      ("grant_type", "authorization_code"), ("code_verifier", verifier)]
        request.httpBody = Data(fields.map { "\($0)=\(Self.formEncoded($1))" }.joined(separator: "&").utf8)
        return request
    }

    /// Who signed in, from the ID token in the token answer. The token came straight from Google over HTTPS, so its
    /// signature is not checked again (OpenID Connect Core §3.1.3.7); it must still be for UVVA and from Google.
    public func identity(fromTokenResponse data: Data) throws -> AuthIdentity {
        struct Response: Decodable { var id_token: String }
        struct Claims: Decodable { var iss: String; var aud: String; var sub: String; var given_name: String? }
        guard let token = try? JSONDecoder().decode(Response.self, from: data).id_token else { throw Failure.badToken }
        let parts = token.split(separator: ".")
        guard parts.count == 3, let payload = Self.base64URLDecoded(String(parts[1])),
              let claims = try? JSONDecoder().decode(Claims.self, from: payload),
              claims.aud == clientID,
              ["https://accounts.google.com", "accounts.google.com"].contains(claims.iss),
              !claims.sub.isEmpty else { throw Failure.badToken }
        let name = claims.given_name?.trimmingCharacters(in: .whitespacesAndNewlines)
        return AuthIdentity(provider: .google, userID: claims.sub, givenName: name?.isEmpty == false ? name : nil)
    }

    // MARK: Encoding

    static func randomToken() -> String {
        var generator = SystemRandomNumberGenerator()
        return base64URLEncoded(Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generator) }))
    }

    static func challenge(for verifier: String) -> String {
        base64URLEncoded(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    static func base64URLEncoded(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func base64URLDecoded(_ text: String) -> Data? {
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }

    /// Google's codes carry `/`, and a `+` would read as a space: only unreserved characters go as they are.
    static func formEncoded(_ value: String) -> String {
        let unreserved = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }
}
