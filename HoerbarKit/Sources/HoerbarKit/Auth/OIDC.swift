import Foundation
import CryptoKit

/// OpenID Connect login with PKCE for native apps against an ABS server.
/// Flow (verified against ABS docs + reference clients):
/// 1. `GET /auth/openid?client_id=Audiobookshelf-App&redirect_uri=hoerbar://oauth
///     &response_type=code&code_challenge=…&code_challenge_method=S256&state=…` in a web session.
/// 2. IdP redirects to `hoerbar://oauth?code=…&state=…`.
/// 3. `GET /auth/openid/callback?state=…&code=…&code_verifier=…&x-return-tokens=true`
///    with the same cookie session → returns the ABS login response (user incl. tokens).
public struct OIDCFlow: Sendable {
    public static let clientId = "Audiobookshelf-App"
    public static let redirectURI = "hoerbar://oauth"

    public let codeVerifier: String
    public let codeChallenge: String
    public let state: String

    public init() {
        self.codeVerifier = Self.randomString(length: 64)
        let hash = SHA256.hash(data: Data(codeVerifier.utf8))
        self.codeChallenge = Self.base64URL(Data(hash))
        self.state = Self.randomString(length: 24)
    }

    /// The authorization URL to open in `ASWebAuthenticationSession`.
    public func authorizationURL(serverURL: URL) -> URL {
        var components = URLComponents(url: serverURL.appendingPathComponent("auth/openid"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Self.clientId),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state)
        ]
        return components.url!
    }

    /// The callback URL to finalize the flow (`GET /auth/openid/callback`).
    public func callbackURL(serverURL: URL, redirect: URL) throws -> URL {
        guard redirect.scheme == "hoerbar", redirect.host == "oauth" else {
            throw ABSError.serverError(message: "Unexpected OIDC callback URL.")
        }
        guard let components = URLComponents(url: redirect, resolvingAgainstBaseURL: false),
              let items = components.queryItems else {
            throw ABSError.serverError(message: "OIDC callback missing query.")
        }
        if let error = items.first(where: { $0.name == "error" })?.value {
            let desc = items.first(where: { $0.name == "error_description" })?.value ?? ""
            throw ABSError.serverError(message: "OIDC login failed: \(error) \(desc)")
        }
        guard items.first(where: { $0.name == "state" })?.value == state else {
            throw ABSError.serverError(message: "OIDC state mismatch.")
        }
        guard let code = items.first(where: { $0.name == "code" })?.value else {
            throw ABSError.serverError(message: "OIDC callback missing code.")
        }
        var cb = URLComponents(url: serverURL.appendingPathComponent("auth/openid/callback"), resolvingAgainstBaseURL: false)!
        cb.queryItems = [
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: codeVerifier),
            URLQueryItem(name: "x-return-tokens", value: "true")
        ]
        return cb.url!
    }

    // MARK: - PKCE helpers

    static func randomString(length: Int) -> String {
        let chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
        return String((0..<length).compactMap { _ in chars.randomElement() })
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
