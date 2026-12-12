import Testing
import Foundation
import CryptoKit
@testable import HoerbarKit

struct OIDCFlowTests {
    @Test func pkceChallengeMatchesRFC7636Vector() {
        // RFC 7636 Appendix B test vector.
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        let expected = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
        #expect(OIDCFlow.base64URL(Data(CryptoKit.SHA256.hash(data: Data(verifier.utf8)))) == expected)
    }

    @Test func authorizationURLContainsRequiredParams() {
        let flow = OIDCFlow()
        let url = flow.authorizationURL(serverURL: URL(string: "https://abs.example.com")!)
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        #expect(comps.path == "/auth/openid")
        let items = comps.queryItems ?? []
        #expect(items.first(where: { $0.name == "client_id" })?.value == "Audiobookshelf-App")
        #expect(items.first(where: { $0.name == "redirect_uri" })?.value == "hoerbar://oauth")
        #expect(items.first(where: { $0.name == "response_type" })?.value == "code")
        #expect(items.first(where: { $0.name == "code_challenge_method" })?.value == "S256")
        #expect(items.first(where: { $0.name == "code_challenge" })?.value == flow.codeChallenge)
        #expect(items.first(where: { $0.name == "state" })?.value == flow.state)
    }

    @Test func callbackRejectsWrongState() {
        let flow = OIDCFlow()
        let redirect = URL(string: "hoerbar://oauth?code=abc&state=wrong")!
        #expect(throws: ABSError.self) {
            _ = try flow.callbackURL(serverURL: URL(string: "https://abs.example.com")!, redirect: redirect)
        }
    }

    @Test func callbackRejectsErrorParam() {
        let flow = OIDCFlow()
        let redirect = URL(string: "hoerbar://oauth?error=access_denied&error_description=nope&state=\(flow.state)")!
        #expect(throws: ABSError.self) {
            _ = try flow.callbackURL(serverURL: URL(string: "https://abs.example.com")!, redirect: redirect)
        }
    }

    @Test func callbackBuildsCallbackURL() throws {
        let flow = OIDCFlow()
        let redirect = URL(string: "hoerbar://oauth?code=thecode&state=\(flow.state)")!
        let cb = try flow.callbackURL(serverURL: URL(string: "https://abs.example.com")!, redirect: redirect)
        let comps = URLComponents(url: cb, resolvingAgainstBaseURL: false)!
        #expect(comps.path == "/auth/openid/callback")
        let items = comps.queryItems ?? []
        #expect(items.first(where: { $0.name == "code" })?.value == "thecode")
        #expect(items.first(where: { $0.name == "code_verifier" })?.value == flow.codeVerifier)
        #expect(items.first(where: { $0.name == "x-return-tokens" })?.value == "true")
    }

    @Test func callbackRejectsWrongScheme() {
        let flow = OIDCFlow()
        let redirect = URL(string: "https://evil.com/oauth?code=abc&state=\(flow.state)")!
        #expect(throws: ABSError.self) {
            _ = try flow.callbackURL(serverURL: URL(string: "https://abs.example.com")!, redirect: redirect)
        }
    }
}
