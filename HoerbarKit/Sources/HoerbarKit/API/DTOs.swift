import Foundation

/// Protocol for the Audiobookshelf API client.
public protocol ABSClient: Sendable {
    var serverURL: URL { get }

    func getServerStatus() async throws -> ServerStatus
    func login(username: String, password: String) async throws -> LoginResponse
}

/// Server status response from `GET /status`.
public struct ServerStatus: Codable, Sendable {
    public let version: String
    public let isInit: Bool
    public let mediaType: String?
}

/// Login response from `POST /login`.
public struct LoginResponse: Codable, Sendable {
    public let user: ABSUser
    public let userToken: String?
    public let accessToken: String?
    public let refreshToken: String?
}

/// Authenticated user from the ABS API.
public struct ABSUser: Codable, Sendable {
    public let id: String
    public let username: String
    public let email: String?
    public let type: String
    public let permissions: [String: Bool]?
}
