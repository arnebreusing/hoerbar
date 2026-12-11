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
}

/// Authenticated user from the ABS API.
/// Verified: `accessToken` (JWT) and `refreshToken` are fields on the user object.
/// `permissions` is a nested object — decoded loosely as a dictionary.
public struct ABSUser: Codable, Sendable {
    public let id: String
    public let username: String
    public let email: String?
    public let type: String
    public let accessToken: String?
    public let refreshToken: String?

    enum CodingKeys: String, CodingKey {
        case id, username, email, type, accessToken, refreshToken
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        username = try c.decode(String.self, forKey: .username)
        email = try c.decodeIfPresent(String.self, forKey: .email)
        type = try c.decode(String.self, forKey: .type)
        accessToken = try c.decodeIfPresent(String.self, forKey: .accessToken)
        refreshToken = try c.decodeIfPresent(String.self, forKey: .refreshToken)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(username, forKey: .username)
        try c.encodeIfPresent(email, forKey: .email)
        try c.encode(type, forKey: .type)
        try c.encodeIfPresent(accessToken, forKey: .accessToken)
        try c.encodeIfPresent(refreshToken, forKey: .refreshToken)
    }
}
