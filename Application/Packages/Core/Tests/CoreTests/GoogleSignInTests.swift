import Foundation
import Testing
@testable import Core

// MARK: ONB-R29 · Sign in with Google

struct GoogleSignInTests {
    let clientID = "123-abc.apps.googleusercontent.com"
    var flow: GoogleSignIn { GoogleSignIn(clientID: clientID, verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk",
                                          state: "the-state") }

    @Test func callbackScheme_isTheClientIDReversed() {
        #expect(flow.callbackScheme == "com.googleusercontent.apps.123-abc")
    }

    @Test func challenge_isTheRFC7636Example() {
        #expect(GoogleSignIn.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
                == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test func randomToken_isLongEnough_andNeverRepeats() {
        let token = GoogleSignIn.randomToken()
        #expect(token.count == 43)
        #expect(token != GoogleSignIn.randomToken())
    }

    @Test func authorizationURL_asksOnlyTheName_withPKCE() throws {
        let items = try #require(URLComponents(url: flow.authorizationURL, resolvingAgainstBaseURL: false)?.queryItems)
        let query = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        #expect(query["client_id"] == clientID)
        #expect(query["redirect_uri"] == "com.googleusercontent.apps.123-abc:/oauth2redirect")
        #expect(query["scope"] == "openid profile")
        #expect(query["code_challenge"] == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(query["code_challenge_method"] == "S256")
        #expect(query["state"] == "the-state")
    }

    @Test func code_fromGoogleAnswer() throws {
        let answer = URL(string: "com.googleusercontent.apps.123-abc:/oauth2redirect?state=the-state&code=4/0Ab-x")!
        #expect(try flow.code(from: answer) == "4/0Ab-x")
    }

    @Test func code_ofAnotherRun_isRefused() {
        let answer = URL(string: "com.googleusercontent.apps.123-abc:/oauth2redirect?state=other&code=4/0Ab")!
        #expect(throws: GoogleSignIn.Failure.wrongState) { try flow.code(from: answer) }
    }

    @Test func ONB_R38_personSaidNo_isLikeClosingTheSheet() throws {
        let answer = URL(string: "com.googleusercontent.apps.123-abc:/oauth2redirect?state=the-state&error=access_denied")!
        #expect(try flow.code(from: answer) == nil)
    }

    @Test func otherGoogleError_fails() {
        let answer = URL(string: "com.googleusercontent.apps.123-abc:/oauth2redirect?state=the-state&error=invalid_request")!
        #expect(throws: GoogleSignIn.Failure.refused("invalid_request")) { try flow.code(from: answer) }
    }

    @Test func tokenRequest_sendsTheVerifier_andEncodesTheCode() throws {
        let request = flow.tokenRequest(code: "4/0Ab+x")
        let body = try #require(request.httpBody.flatMap { String(data: $0, encoding: .utf8) })
        #expect(request.httpMethod == "POST")
        #expect(body.contains("code=4%2F0Ab%2Bx"))
        #expect(body.contains("code_verifier=dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"))
        #expect(body.contains("grant_type=authorization_code"))
        #expect(!body.contains("client_secret"))
    }

    // MARK: ONB-R14a · O nome vem do Google

    @Test func identity_fromTheIDToken() throws {
        let data = tokenResponse(["iss": "https://accounts.google.com", "aud": clientID, "sub": "1077", "given_name": "Elisa"])
        #expect(try flow.identity(fromTokenResponse: data)
                == AuthIdentity(provider: .google, userID: "1077", givenName: "Elisa"))
    }

    @Test func identity_withoutAName_opensTheNameEmpty() throws {
        let data = tokenResponse(["iss": "accounts.google.com", "aud": clientID, "sub": "1077", "given_name": "  "])
        #expect(try flow.identity(fromTokenResponse: data).givenName == nil)
    }

    @Test func identity_forAnotherApp_isRefused() {
        let data = tokenResponse(["iss": "https://accounts.google.com", "aud": "other.apps.googleusercontent.com",
                                  "sub": "1077"])
        #expect(throws: GoogleSignIn.Failure.badToken) { try flow.identity(fromTokenResponse: data) }
    }

    @Test func identity_fromAnotherIssuer_isRefused() {
        let data = tokenResponse(["iss": "https://evil.example", "aud": clientID, "sub": "1077"])
        #expect(throws: GoogleSignIn.Failure.badToken) { try flow.identity(fromTokenResponse: data) }
    }

    @Test func identity_withoutToken_fails() {
        #expect(throws: GoogleSignIn.Failure.badToken) {
            try flow.identity(fromTokenResponse: Data(#"{"error":"invalid_grant"}"#.utf8))
        }
    }

    private func tokenResponse(_ claims: [String: String]) -> Data {
        let header = GoogleSignIn.base64URLEncoded(Data(#"{"alg":"RS256"}"#.utf8))
        let payload = GoogleSignIn.base64URLEncoded(try! JSONSerialization.data(withJSONObject: claims))
        let json = ["id_token": "\(header).\(payload).signature", "access_token": "ya29"]
        return try! JSONSerialization.data(withJSONObject: json)
    }
}
