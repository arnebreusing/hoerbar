import Foundation

/// Protocol for the Audiobookshelf API client.
public protocol ABSClient: Sendable {
    var serverURL: URL { get }

    func getServerStatus() async throws -> ServerStatus
    func login(username: String, password: String) async throws -> LoginResponse
}

/// Server status response from `GET /status`.
/// Verified against audiobooks.dev (ABS 2.38.0):
/// `{ "app": "audiobookshelf", "isInit": true, "language": "en-us",
///    "serverVersion": "2.38.0", "authMethods": ["local"], "authFormData": {...} }`
public struct ServerStatus: Codable, Sendable {
    public let app: String?
    public let isInit: Bool
    public let language: String?
    public let serverVersion: String
    public let authMethods: [String]
}

/// Login response from `POST /login`.
/// Verified against audiobooks.dev (ABS 2.38.0): tokens are inside the `user` object.
public struct LoginResponse: Codable, Sendable {
    public let user: ABSUser
    public let serverSettings: [String: String]?

    enum CodingKeys: String, CodingKey {
        case user, serverSettings
    }
}

/// Authenticated user from the ABS API.
/// Verified: `accessToken` (JWT) and `refreshToken` are fields on the user object.
public struct ABSUser: Codable, Sendable {
    public let id: String
    public let username: String
    public let email: String?
    public let type: String
    public let accessToken: String?
    public let refreshToken: String?
    public let permissions: [String: Bool]?
}
