import Foundation

/// Concrete `ABSClient` backed by `URLSession`.
public actor ABSClientImpl: ABSClient {
    public let serverURL: URL

    private let session: URLSession
    private var accessToken: String?
    private var refreshToken: String?

    public init(serverURL: URL, session: URLSession = .shared) {
        self.serverURL = serverURL
        self.session = session
    }

    /// Current access token, for raw/debug requests outside the typed API.
    public func accessTokenSnapshot() async -> String? { accessToken }

    /// Replace stored tokens (used when restoring a session from the Keychain).
    public func setTokens(access: String, refresh: String?) async {
        self.accessToken = access
        self.refreshToken = refresh
    }

    // MARK: - Private helpers

    private func request(
        path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var components = URLComponents(url: serverURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if let queryItems { components.queryItems = queryItems }
        var req = URLRequest(url: components.url!)
        req.httpMethod = method
        if let token = accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw ABSError.networkError(underlying: "No HTTP response")
        }
        return (data, http)
    }

    private func checkStatus(_ http: HTTPURLResponse) throws {
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 { throw ABSError.notAuthenticated }
            throw ABSError.httpError(statusCode: http.statusCode, message: nil)
        }
    }

    // MARK: - Public API

    public func getServerStatus() async throws -> ServerStatus {
        let (data, http) = try await request(path: "status")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ServerStatus.self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func login(username: String, password: String) async throws -> LoginResponse {
        let (data, http) = try await request(
            path: "login",
            method: "POST",
            body: ["username": username, "password": password]
        )
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 { throw ABSError.authenticationFailed }
            throw ABSError.httpError(statusCode: http.statusCode, message: nil)
        }
        do {
            let loginResponse = try JSONDecoder().decode(LoginResponse.self, from: data)
            self.accessToken = loginResponse.user.accessToken
            self.refreshToken = loginResponse.user.refreshToken
            return loginResponse
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func getMe() async throws -> ABSUser {
        let (data, http) = try await request(path: "api/me")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSUser.self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func getLibraries() async throws -> [ABSLibrary] {
        let (data, http) = try await request(path: "api/libraries")
        try checkStatus(http)
        do {
            let wrapper = try JSONDecoder().decode(LibrariesResponse.self, from: data)
            return wrapper.libraries
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func getPersonalizedShelves(libraryId: String) async throws -> [ABSShelf] {
        let (data, http) = try await request(path: "api/libraries/\(libraryId)/personalized")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode([ABSShelf].self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func getLibraryItems(libraryId: String, limit: Int = 20) async throws -> ABSLibraryItemsPage {
        let (data, http) = try await request(
            path: "api/libraries/\(libraryId)/items",
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSLibraryItemsPage.self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func getItem(id: String) async throws -> ABSItem {
        let (data, http) = try await request(
            path: "api/items/\(id)",
            queryItems: [URLQueryItem(name: "expanded", value: "1")]
        )
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSItem.self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    public func startPlayback(itemId: String) async throws -> ABSPlaybackSession {
        let (data, http) = try await request(path: "api/items/\(itemId)/play", method: "POST")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSPlaybackSession.self, from: data)
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    /// Exchange the refresh token for a new token pair via `POST /auth/refresh`.
    /// Verified: refresh tokens are only valid on this endpoint (ABS ≥ 2.26, CVE-2026-73085 fixed in 2.36).
    public func refreshTokens() async throws -> TokenPair {
        guard let refresh = refreshToken else {
            throw ABSError.notAuthenticated
        }
        var req = URLRequest(url: serverURL.appendingPathComponent("auth/refresh"))
        req.httpMethod = "POST"
        req.setValue("Bearer \(refresh)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = Data("{}".utf8)

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw ABSError.networkError(underlying: "No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw ABSError.notAuthenticated
        }
        do {
            let pair = try JSONDecoder().decode(TokenPair.self, from: data)
            self.accessToken = pair.accessToken
            if let r = pair.refreshToken { self.refreshToken = r }
            return pair
        } catch {
            throw ABSError.decodingError(underlying: error.localizedDescription)
        }
    }

    // MARK: - Internal DTOs

    private struct LibrariesResponse: Codable {
        let libraries: [ABSLibrary]
    }
}
