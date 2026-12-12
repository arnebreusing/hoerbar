import Foundation

/// Concrete `ABSClient` backed by `URLSession`.
public actor ABSClientImpl: ABSClient {
    public let serverURL: URL

    private let session: URLSession
    private var accessToken: String?
    private var refreshToken: String?
    private var refreshTask: Task<Void, Error>?
    private var onTokensRotated: (@Sendable (String, String?) async -> Void)?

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

    /// Called after a successful token refresh so the caller can persist rotated tokens.
    public func setTokenRotationHandler(_ handler: (@Sendable (String, String?) async -> Void)?) async {
        self.onTokensRotated = handler
    }

    // MARK: - Private helpers

    private func requestRaw(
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

    /// Perform a request; on 401, single-flight refresh and retry once.
    private func request(
        path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var result = try await requestRaw(path: path, method: method, body: body, queryItems: queryItems)
        if result.1.statusCode == 401, refreshToken != nil {
            try await refreshSingleFlight()
            result = try await requestRaw(path: path, method: method, body: body, queryItems: queryItems)
        }
        return result
    }

    private func refreshSingleFlight() async throws {
        if let task = refreshTask {
            try await task.value
            return
        }
        let task = Task<Void, Error> { _ = try await self.refreshTokens() }
        refreshTask = task
        defer { refreshTask = nil }
        try await task.value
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
            throw ABSError.decoding(error)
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
            throw ABSError.decoding(error)
        }
    }

    public func getMe() async throws -> ABSUser {
        let (data, http) = try await request(path: "api/me")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSUser.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    public func getLibraries() async throws -> [ABSLibrary] {
        let (data, http) = try await request(path: "api/libraries")
        try checkStatus(http)
        do {
            let wrapper = try JSONDecoder().decode(LibrariesResponse.self, from: data)
            return wrapper.libraries
        } catch {
            throw ABSError.decoding(error)
        }
    }

    public func getPersonalizedShelves(libraryId: String) async throws -> [ABSShelf] {
        let (data, http) = try await request(path: "api/libraries/\(libraryId)/personalized")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode([ABSShelf].self, from: data)
        } catch {
            throw ABSError.decoding(error)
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
            throw ABSError.decoding(error)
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
            throw ABSError.decoding(error)
        }
    }

    public func startPlayback(itemId: String) async throws -> ABSPlaybackSession {
        let (data, http) = try await request(path: "api/items/\(itemId)/play", method: "POST")
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSPlaybackSession.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    /// Start a playback session with direct play (per-file tracks), preferred over HLS.
    /// Verified: `forceDirectPlay` is a POST body parameter, not a query param.
    public func startPlaybackDirect(itemId: String, episodeId: String? = nil) async throws -> ABSPlaybackSession {
        let path = episodeId.map { "api/items/\(itemId)/play/\($0)" } ?? "api/items/\(itemId)/play"
        let (data, http) = try await request(
            path: path,
            method: "POST",
            body: ["forceDirectPlay": true, "mediaPlayer": "hoerbar"]
        )
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSPlaybackSession.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    /// Current user's progress for an item. Returns nil on 404 (no progress yet).
    public func getProgress(itemId: String) async throws -> ABSMediaProgress? {
        let (data, http) = try await request(path: "api/me/progress/\(itemId)")
        if http.statusCode == 404 { return nil }
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSMediaProgress.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    /// Current user's progress for an episode: `GET /api/me/progress/:itemId/:episodeId` (404 → nil).
    public func getEpisodeProgress(itemId: String, episodeId: String) async throws -> ABSMediaProgress? {
        let (data, http) = try await request(path: "api/me/progress/\(itemId)/\(episodeId)")
        if http.statusCode == 404 { return nil }
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSMediaProgress.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    /// Update progress (e.g. mark finished): `PATCH /api/me/progress/:itemId[/:episodeId]`.
    public func updateProgress(itemId: String, episodeId: String?, isFinished: Bool?, currentTime: Double?) async throws {
        let path = episodeId.map { "api/me/progress/\(itemId)/\($0)" } ?? "api/me/progress/\(itemId)"
        var body: [String: Any] = [:]
        if let isFinished { body["isFinished"] = isFinished }
        if let currentTime { body["currentTime"] = currentTime }
        let (_, http) = try await request(path: path, method: "PATCH", body: body)
        try checkStatus(http)
    }

    /// Periodic progress sync. Body: `{ currentTime, timeListened, duration }`.
    public func syncSession(sessionId: String, currentTime: Double, timeListened: Double, duration: Double) async throws {
        let (_, http) = try await request(
            path: "api/session/\(sessionId)/sync",
            method: "POST",
            body: ["currentTime": currentTime, "timeListened": timeListened, "duration": duration]
        )
        try checkStatus(http)
    }

    /// Close the session, sending the final position as a last sync in the body.
    public func closeSession(sessionId: String, currentTime: Double, timeListened: Double) async throws {
        let (_, http) = try await request(
            path: "api/session/\(sessionId)/close",
            method: "POST",
            body: ["currentTime": currentTime, "timeListened": timeListened]
        )
        try checkStatus(http)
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
            if let handler = onTokensRotated {
                let access = pair.accessToken
                let refresh = pair.refreshToken
                Task { await handler(access, refresh) }
            }
            return pair
        } catch {
            throw ABSError.decoding(error)
        }
    }

    /// Complete an OIDC login: verify the callback and exchange the code at `/auth/openid/callback`.
    public func finishOIDCLogin(flow: OIDCFlow, redirect: URL) async throws -> LoginResponse {
        let callbackURL = try flow.callbackURL(serverURL: serverURL, redirect: redirect)
        guard let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false) else {
            throw ABSError.invalidURL
        }
        let (data, http) = try await requestRaw(
            path: "auth/openid/callback",
            queryItems: components.queryItems
        )
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 { throw ABSError.authenticationFailed }
            throw ABSError.httpError(statusCode: http.statusCode, message: nil)
        }
        do {
            let response = try JSONDecoder().decode(LoginResponse.self, from: data)
            self.accessToken = response.user.accessToken
            self.refreshToken = response.user.refreshToken
            if let handler = onTokensRotated {
                Task { await handler(response.user.accessToken ?? "", response.user.refreshToken) }
            }
            return response
        } catch let error as ABSError {
            throw error
        } catch {
            throw ABSError.decoding(error)
        }
    }

    public func searchLibrary(libraryId: String, query: String, limit: Int = 12) async throws -> ABSSearchResults {
        let (data, http) = try await request(
            path: "api/libraries/\(libraryId)/search",
            queryItems: [
                URLQueryItem(name: "q", value: query),
                URLQueryItem(name: "limit", value: "\(limit)")
            ]
        )
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSSearchResults.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    public func getSeries(libraryId: String, limit: Int = 50) async throws -> ABSSeriesPage {
        let (data, http) = try await request(
            path: "api/libraries/\(libraryId)/series",
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSSeriesPage.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    public func getAuthors(libraryId: String, limit: Int = 50) async throws -> ABSAuthorPage {
        let (data, http) = try await request(
            path: "api/libraries/\(libraryId)/authors",
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        try checkStatus(http)
        do {
            return try JSONDecoder().decode(ABSAuthorPage.self, from: data)
        } catch {
            throw ABSError.decoding(error)
        }
    }

    /// Cover image URL for an item. No auth needed beyond the usual bearer header on fetch.
    public nonisolated func coverURL(itemId: String, width: Int = 300) -> URL {
        serverURL.appendingPathComponent("api/items/\(itemId)/cover")
            .appending(queryItems: [URLQueryItem(name: "width", value: "\(width)")])
    }

    // MARK: - Internal DTOs

    private struct LibrariesResponse: Codable {
        let libraries: [ABSLibrary]
    }
}
